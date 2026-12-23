'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const http = require('node:http');
const {createVerifier, createGateway, configFromEnv} = require('./gateway.cjs');

const {publicKey, privateKey} = crypto.generateKeyPairSync('rsa',{modulusLength:2048});
const jwk = {...publicKey.export({format:'jwk'}), kid:'test-key', alg:'RS256', use:'sig'};
const cfg = {
  audience:'app-aud-123',issuer:'https://takuto.cloudflareaccess.com',
  jwksUrl:'https://takuto.cloudflareaccess.com/cdn-cgi/access/certs',
  origin:new URL('http://127.0.0.1:8099'),backendKey:'not-a-real-secret',listenPort:0
};
function jwt(override={},headerOverride={}) {
  const now = Math.floor(Date.now()/1000);
  const h={typ:'JWT',alg:'RS256',kid:'test-key',...headerOverride};
  const p={iss:cfg.issuer,aud:[cfg.audience],sub:'user-id',exp:now+900,iat:now,...override};
  const b64=x=>Buffer.from(JSON.stringify(x)).toString('base64url');
  const encoded=b64(h)+'.'+b64(p);
  return encoded+'.'+crypto.sign('RSA-SHA256',Buffer.from(encoded),privateKey).toString('base64url');
}
const mockedFetch=async () => new Response(JSON.stringify({keys:[jwk]}),{status:200});
const verifier=createVerifier(cfg,mockedFetch);

test('JWT rejects invalid structure and missing token',async()=>{
  await assert.rejects(()=>verifier(),/Invalid JWT/);
  await assert.rejects(()=>verifier('bad-token'),/Invalid JWT/);
});
test('JWT accepts a signed and appropriately scoped Access assertion', async()=>{
  assert.equal((await verifier(jwt())).sub,'user-id');
});
test('JWT refuses incorrect audience and issuer', async()=>{
  await assert.rejects(()=>verifier(jwt({aud:['other-app']})),/JWT claims invalid/);
  await assert.rejects(()=>verifier(jwt({iss:'https://evil.example.com'})),/JWT claims invalid/);
});
test('JWT refuses expired and future-issued tokens',async()=>{
  await assert.rejects(()=>verifier(jwt({exp:Math.floor(Date.now()/1000)-1000})),/JWT claims invalid/);
  await assert.rejects(()=>verifier(jwt({nbf:Math.floor(Date.now()/1000)+1000})),/JWT claims invalid/);
});
test('JWT refuses bad signature, even with valid header and claims',async()=>{
  const parts=jwt().split('.');
  const sig=Buffer.from(parts[2],'base64url');
  sig[0] ^= 0x01;
  parts[2]=sig.toString('base64url');
  const bad=parts.join('.');
  await assert.rejects(()=>verifier(bad),/JWT signature invalid/);
});
test('JWT refuses none algorithm',async()=>{
  await assert.rejects(()=>verifier(jwt({},{alg:'none'})),/Untrusted JWT/);
});
test('configuration enforces approved in-cluster origin',()=>{
  const env={CF_ACCESS_AUD:'a',CF_ACCESS_ISS:'b',CF_ACCESS_JWKS_URL:cfg.jwksUrl,HINDSIGHT_ORIGIN:'http://malicious.example.com',HINDSIGHT_BACKEND_KEY:'x'};
  assert.throws(()=>configFromEnv(env),/approved in-cluster/);
});

test('MCP gateway authenticates before proxying, restricts paths, and injects private key',async(t)=>{
  const calls=[];
  const upstream=http.createServer((req,res)=>{
    const chunks=[];
    req.on('data',chunk=>chunks.push(chunk));
    req.on('end',()=>{
      calls.push({url:req.url,authorization:req.headers.authorization,cfJwt:req.headers['cf-access-jwt-assertion'],userAuth:req.headers['x-api-key'],bankHeader:req.headers['x-bank-id'],method:req.method,body:Buffer.concat(chunks).toString()});
      res.writeHead(200,{'content-type':'application/json','mcp-session-id':'session-1'});
      res.end(JSON.stringify({success:true}));
    });
  });
  await new Promise(r=>upstream.listen(0,'127.0.0.1',r));
  t.after(()=>upstream.close());
  const gw=createGateway({...cfg,origin:new URL('http://127.0.0.1:'+upstream.address().port)}, {verify:verifier});
  await new Promise(r=>gw.listen(0,'127.0.0.1',r));
  t.after(()=>gw.close());
  const base='http://127.0.0.1:'+gw.address().port;
  const anon=await fetch(base+'/mcp',{method:'POST',body:'{}'});
  assert.equal(anon.status,401);
  assert.equal(calls.length,0);
  const other=await fetch(base+'/v1/default/banks',{headers:{'Cf-Access-Jwt-Assertion':jwt()}});
  assert.equal(other.status,404);
  assert.equal(calls.length,0);
  const ok=await fetch(base+'/mcp',{method:'POST',headers:{'Cf-Access-Jwt-Assertion':jwt(),'Authorization':'Bearer fake-client-secret','X-Bank-Id':'untrusted-client-bank','Content-Type':'application/json'},body:JSON.stringify({jsonrpc:'2.0',method:'tools/list',id:7})});
  assert.equal(ok.status,200);
  assert.equal(ok.headers.get('mcp-session-id'),'session-1');
  assert.deepEqual(await ok.json(),{success:true});
  assert.equal(calls.length,1);
  assert.equal(calls[0].url,'/mcp/');
  assert.equal(calls[0].authorization,'Bearer not-a-real-secret');
  assert.equal(calls[0].cfJwt,undefined);
  assert.equal(calls[0].userAuth,undefined);
  assert.equal(calls[0].bankHeader,'personal');
  const researchCall={jsonrpc:'2.0',method:'tools/call',params:{name:'recall',arguments:{bank_id:'research',query:'RTPS'}},id:8};
  const research=await fetch(base+'/mcp/',{method:'POST',headers:{'Cf-Access-Jwt-Assertion':jwt(),'Content-Type':'application/json'},body:JSON.stringify(researchCall)});
  assert.equal(research.status,200);
  assert.equal(calls[1].url,'/mcp/');
  assert.equal(calls[1].bankHeader,'personal');
  assert.deepEqual(JSON.parse(calls[1].body),researchCall);
  const researchOnly=await fetch(base+'/mcp/research/',{method:'POST',headers:{'Cf-Access-Jwt-Assertion':jwt(),'X-Bank-Id':'personal','Content-Type':'application/json'},body:JSON.stringify({jsonrpc:'2.0',method:'tools/list',id:9})});
  assert.equal(researchOnly.status,200);
  assert.equal(calls[2].url,'/mcp/');
  assert.equal(calls[2].bankHeader,'research');
  const crossBank=await fetch(base+'/mcp/research/',{method:'POST',headers:{'Cf-Access-Jwt-Assertion':jwt(),'Content-Type':'application/json'},body:JSON.stringify({jsonrpc:'2.0',method:'tools/call',params:{name:'recall',arguments:{bank_id:'personal',query:'private'}},id:10})});
  assert.equal(crossBank.status,403);
  assert.equal(calls.length,3);
  const anonResearch=await fetch(base+'/mcp/research/',{method:'POST',body:'{}'});
  assert.equal(anonResearch.status,401);
});
