# Umgebung staging. Eigener State in diesem Ordner, Ressourcen im Modul ../../modules/tictactest.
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

  environment = "staging"
  ami_id      = "ami-00f43ee0e98d52529" # dieselbe AMI wie prod (Paritaet)

  # Name aus der Zeit vor der Aufteilung: ein neuer Stack-Name wuerde Bucket und URL neu erstellen
  frontend_stack_name = "tictactest-frontend"
}

# Uebernahme der bestehenden Umgebung: die Ressourcen lagen vorher direkt im Root-Modul infra/
moved {
  from = aws_security_group.console
  to   = module.tictactest.aws_security_group.console
}
moved {
  from = aws_instance.console
  to   = module.tictactest.aws_instance.console
}
moved {
  from = aws_eip.console
  to   = module.tictactest.aws_eip.console
}
moved {
  from = aws_cloudformation_stack.frontend
  to   = module.tictactest.aws_cloudformation_stack.frontend
}
moved {
  from = terraform_data.empty_bucket_on_destroy
  to   = module.tictactest.terraform_data.empty_bucket_on_destroy
}
moved {
  from = aws_s3_object.config
  to   = module.tictactest.aws_s3_object.config
}

output "play_url" { value = module.tictactest.play_url }
output "console_url" { value = module.tictactest.console_url }
output "version_url" { value = module.tictactest.version_url }
output "bucket_name" { value = module.tictactest.bucket_name }
output "instance_id" { value = module.tictactest.instance_id }
