terraform {
  required_version = ">= 1.8.0"

  required_providers {
    ztc = {
      source  = "zscaler/ztc"
      version = ">= 0.3.2"
    }
  }
}
