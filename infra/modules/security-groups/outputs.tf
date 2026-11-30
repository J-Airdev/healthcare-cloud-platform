output "alb_sg_id" {
  value = aws_security_group.alb.id
}

output "app_sg_id" {
  value = aws_security_group.app.id
}

output "lambda_sg_id" {
  value = aws_security_group.lambda.id
}

output "db_sg_id" {
  value = aws_security_group.db.id
}
