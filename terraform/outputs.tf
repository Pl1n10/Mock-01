output "public_ip" {
  value       = aws_instance.web.public_ip
  description = "Public IP of the web server"
}

output "public_dns" {
  value       = aws_instance.web.public_dns
  description = "Public DNS of the web server"
}
