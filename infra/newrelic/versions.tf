terraform {
  required_version = ">= 1.5"

  required_providers {
    newrelic = {
      source  = "newrelic/newrelic"
      version = "~> 3.0"
    }
  }

  # Estado separado da infra AWS (a configuração do New Relic só faz sentido depois que o cluster
  # está enviando telemetria, e sobrevive ao teardown da infra).
  backend "s3" {}
}

provider "newrelic" {
  account_id = var.newrelic_account_id
  api_key    = var.newrelic_api_key # User API key (NRAK-...)
  region     = var.newrelic_region
}
