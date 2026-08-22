terraform {
  required_version = "~> 1.14"

  backend "local" {}
}

provider "aws" {
  region  = local.region
  profile = "default"
}

locals {
  proj   = "wgr"
  region = "eu-central-1" # Paris
  user   = "ubuntu"

  default_ami           = "ami-0df5c15a5f998e2ab" # Ubuntu 64bit arm
  default_instance_type = "t4g.small"
  default_public_key    = join(".", [local.proj, "pub"]) // will return "key_name.pub"
  subdomain             = local.proj
  tags = {
    Name = local.proj
  }
}


resource "aws_vpc" "default" {
  cidr_block = "10.0.0.0/16"
  tags       = local.tags
}

resource "aws_internet_gateway" "default" {
  vpc_id = aws_vpc.default.id
  tags   = local.tags
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.default.id
  tags   = local.tags

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.default.id
  }
}

resource "aws_route_table_association" "public" {
  route_table_id = aws_route_table.public.id
  subnet_id      = aws_subnet.public.id
}

resource "aws_subnet" "public" {
  cidr_block              = "10.0.1.0/24"
  vpc_id                  = aws_vpc.default.id
  map_public_ip_on_launch = true
  tags                    = local.tags
}

resource "aws_key_pair" "default" {
  key_name   = local.proj
  public_key = file(join("/", [pathexpand("~/.ssh"), local.default_public_key]))
}

resource "aws_security_group" "default" {
  vpc_id = aws_vpc.default.id
  tags   = local.tags
  name   = "Default SG"

  ingress {
    from_port   = 22
    protocol    = "tcp"
    to_port     = 22
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    protocol    = "tcp"
    to_port     = 443
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 51820
    protocol    = "tcp"
    to_port     = 51820
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 51820
    protocol    = "udp"
    to_port     = 51820
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    protocol    = "-1"
    to_port     = 0
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_eip" "ip" {
  instance   = aws_instance.public.id
  tags       = local.tags
  depends_on = [aws_instance.public]
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_instance" "public" {
  ami                    = local.default_ami
  instance_type          = local.default_instance_type
  subnet_id              = aws_subnet.public.id
  key_name               = aws_key_pair.default.key_name
  vpc_security_group_ids = [aws_security_group.default.id]
  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted   = true
  }
  tags = local.tags

  connection {
    # The default username for our AMI
    user = local.user
    host = self.public_ip

    # The connection will use the local SSH agent for authentication.
  }

  # provisioner "local-exec" {
  #   command = "bash.exe provision.sh"
  #   working_dir = "./ansible"
  # }
}


data "aws_route53_zone" "primary" {
  name = "tosha.ch"
}


resource "aws_route53_record" "record_A" {
  name    = local.subdomain
  type    = "A"
  ttl     = 120
  zone_id = data.aws_route53_zone.primary.zone_id
  records = [aws_eip.ip.public_ip]
}
