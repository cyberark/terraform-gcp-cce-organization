# tflint rules for this module. They match the Terraform linting that Nimbus runs in CI
# (the default tflint configuration alone misses these rules), so a lint failure shows up
# in the first Jenkins stage instead of later in the pipeline.
config {
  # Do not load module sources. Some test fixtures call a module that lives in a sibling
  # repository, which does not exist in a Jenkins workspace, and tflint would fail to load them.
  # Every directory is still linted on its own by --recursive.
  call_module_type = "none"
}

plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

rule "terraform_unused_required_providers" {
  enabled = true
}

rule "terraform_standard_module_structure" {
  enabled = true
}

rule "terraform_documented_outputs" {
  enabled = true
}
