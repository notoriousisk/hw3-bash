terraform {
  required_version = ">= 1.5"

  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = "= 0.265.0"
    }
  }
}

locals {
  folder = "ipiris22"
  zone   = "ru-central1-d"
  vm     = "${local.folder}-docker-engine"
}

provider "yandex" {
  zone = local.zone
}

resource "yandex_vpc_network" "bookstore" {
  name = "${local.folder}-network"
}

resource "yandex_vpc_subnet" "bookstore" {
  name           = "${local.folder}-subnet"
  zone           = local.zone
  network_id     = yandex_vpc_network.bookstore.id
  v4_cidr_blocks = ["192.168.10.0/24"]
}

resource "yandex_compute_instance" "bookstore" {
  name        = local.vm
  hostname    = local.vm
  platform_id = "standard-v3"
  zone        = local.zone

  resources {
    cores         = 2
    core_fraction = 20
    memory        = 8
  }

  scheduling_policy {
    preemptible = true
  }

  boot_disk {
    auto_delete = true
    initialize_params {
      name     = "${local.vm}-boot-disk"
      image_id = "fd856o9gre2ce6j9ln6a"
      type     = "network-ssd"
      size     = 25
    }
  }

  network_interface {
    subnet_id = yandex_vpc_subnet.bookstore.id
    nat       = true
  }

  metadata = {
    docker-compose = file("${path.module}/compose.yaml")
    user-data      = <<-YAML
      #cloud-config
      users:
        - name: yc-user
          shell: /bin/bash
          sudo: ALL=(ALL) NOPASSWD:ALL
          ssh_authorized_keys:
            - ${jsonencode(trimspace(file(pathexpand("~/.ssh/${local.vm}.pub"))))}
    YAML
  }
}

output "ssh" {
  value = "ssh -i ~/.ssh/${local.vm} yc-user@${yandex_compute_instance.bookstore.network_interface[0].nat_ip_address}"
}

output "url" {
  value = "http://${yandex_compute_instance.bookstore.network_interface[0].nat_ip_address}:8080"
}
