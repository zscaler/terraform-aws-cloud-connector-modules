output "vpc_id" {
  description = "The ID of the created sandbox VPC."
  value       = aws_vpc.this.id
}

output "endpoint_subnet_id" {
  description = "The subnet where the GWLB Endpoint interface was created."
  value       = aws_subnet.endpoint.id
}

output "workload_subnet_id" {
  description = "The subnet where the test Workload VM resides."
  value       = aws_subnet.workload.id
}

output "workload_instance_id" {
  description = "The EC2 Instance ID of the test workload."
  value       = aws_instance.workload.id
}

output "vpc_endpoint_id" {
  description = "The AWS Gateway Load Balancer Endpoint ID."
  value       = module.gwlb_consumer.endpoint_id
}

output "ssm_connect_command" {
  description = "One-line command to securely connect to the test workload VM via AWS SSM (Zero SSH keys / Zero public IP)."
  value       = "aws ssm start-session --target ${aws_instance.workload.id} --region ${var.aws_region}"
}

output "verification_curl_command" {
  description = "Run this curl command inside the SSM session to verify egress through Zscaler ZTGW."
  value       = "curl -v https://ipinfo.io"
}
