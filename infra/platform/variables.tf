variable "my_ip_cidr" {
  description = "102.22.170.9/32"
  type        = string

  validation {
    condition     = can(cidrhost(var.my_ip_cidr, 0)) && var.my_ip_cidr != "0.0.0.0/0"
    error_message = "Give your own IP as x.x.x.x/32, never 0.0.0.0/0."
  }
}