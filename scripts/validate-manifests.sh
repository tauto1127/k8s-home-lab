#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
flux_schema_root="${repo_root}/.github/schemas/flux/v2.10.2"
render_root="$(mktemp -d)"
sanitized_root="$(mktemp -d)"

cleanup() {
  rm -rf "${render_root}"
  rm -rf "${sanitized_root}"
}
trap cleanup EXIT

cd "${repo_root}"
mkdir -p "${render_root}/kustomize" "${render_root}/helmfile"
: > "${render_root}/source-map.tsv"

ruby scripts/validate-manifest-policy.rb
ruby scripts/validate-flux-ownership.rb

kustomizations=()
while IFS= read -r kustomization; do
  kustomizations+=("${kustomization}")
done < <(ruby scripts/discover-kustomization-roots.rb)
if ((${#kustomizations[@]} == 0)); then
  echo "No Kustomization roots found" >&2
  exit 1
fi

for kustomization in "${kustomizations[@]}"; do
  package_dir="$(dirname "${kustomization}")"
  output_name="${kustomization}.rendered.yaml"
  mkdir -p "${render_root}/kustomize/$(dirname "${output_name}")"
  kubectl kustomize "${package_dir}" > "${render_root}/kustomize/${output_name}"
  printf 'kustomize/%s\t%s\n' "${output_name}" "${kustomization}" >> "${render_root}/source-map.tsv"
done

while IFS= read -r helmfile_path; do
  output_name="${helmfile_path}.rendered.yaml"
  mkdir -p "${render_root}/helmfile/$(dirname "${output_name}")"
  helmfile --file "${helmfile_path}" lint
  helmfile --file "${helmfile_path}" template > "${render_root}/helmfile/${output_name}"
  printf 'helmfile/%s\t%s\n' "${output_name}" "${helmfile_path}" >> "${render_root}/source-map.tsv"
done < <(find . -name helmfile.yaml -type f -not -path './.git/*' | sort | sed 's#^\./##')

rendered_files=()
while IFS= read -r -d '' rendered_file; do
  rendered_files+=("${rendered_file}")
done < <(find "${render_root}" -name '*.yaml' -type f -print0)
if ((${#rendered_files[@]} == 0)); then
  echo "No rendered manifests found" >&2
  exit 1
fi

if ! kubeconform \
  -strict \
  -summary \
  -verbose \
  -output json \
  -ignore-missing-schemas \
  -kubernetes-version 1.36.0 \
  -schema-location default \
  -schema-location "file://${flux_schema_root}" \
  "${rendered_files[@]}" > "${render_root}/kubeconform.json"; then
  # The report goes to a file, so print the failing resources before exiting.
  ruby -rjson -e '
    JSON.parse(File.read(ARGV.fetch(0))).fetch("resources", []).each do |r|
      next unless %w[statusInvalid statusError].include?(r["status"])
      warn "#{r["filename"]}: #{r["kind"]}/#{r["name"]}: #{r["status"]}: #{r["msg"]}"
    end
  ' "${render_root}/kubeconform.json" >&2 || true
  echo "kubeconform failed" >&2
  exit 1
fi

ruby scripts/validate-kubeconform-policy.rb "${render_root}/kubeconform.json"

ruby scripts/validate-rendered-policy.rb "${render_root}" "${render_root}/source-map.tsv" "${sanitized_root}"

gitleaks dir --redact=100 --no-banner --no-color "${repo_root}"
gitleaks dir --redact=100 --no-banner --no-color "${sanitized_root}"
