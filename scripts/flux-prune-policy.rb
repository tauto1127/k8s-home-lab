# Pruning is opt-in per package: `prune: true` must be approved in
# .github/manifest-policy.yaml, and objects that hold data must opt out of it.
PRUNE_PROTECTED_KINDS = %w[Namespace PersistentVolumeClaim PersistentVolume].freeze
PRUNE_ANNOTATION = "kustomize.toolkit.fluxcd.io/prune".freeze

def prune_policy_failures(name, actual, approved, documents)
  unless [nil, true, false].include?(approved)
    return ["approved active Flux Kustomization #{name}: policy prune must be a boolean"]
  end

  expected = approved == true
  return ["approved active Flux Kustomization #{name}: prune must be #{expected}"] unless actual == expected
  return [] unless expected

  documents.filter_map do |document|
    next unless document.is_a?(Hash) && PRUNE_PROTECTED_KINDS.include?(document["kind"])
    next if document.dig("metadata", "annotations", PRUNE_ANNOTATION) == "disabled"

    "pruning Flux Kustomization #{name}: #{document['kind']} #{document.dig('metadata', 'name')} must set #{PRUNE_ANNOTATION}: disabled"
  end
end
