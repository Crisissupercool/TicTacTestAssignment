# Umgebung prod. Eigener State in diesem Ordner, Ressourcen im Modul ../../modules/tictactest.
terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Zugangsdaten aus den Umgebungsvariablen AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, AWS_SESSION_TOKEN
provider "aws" {
  region = "us-east-1"
}

module "tictactest" {
  source = "../../modules/tictactest"

  environment = "prod"
  ami_id      = "ami-00f43ee0e98d52529" # dieselbe AMI wie staging (Paritaet)
}

output "play_url" { value = module.tictactest.play_url }
output "console_url" { value = module.tictactest.console_url }
output "version_url" { value = module.tictactest.version_url }
output "bucket_name" { value = module.tictactest.bucket_name }
output "instance_id" { value = module.tictactest.instance_id }
