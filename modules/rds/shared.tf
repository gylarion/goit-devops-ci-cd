locals {
  actual_engine = var.use_aurora ? (var.engine == "postgres" ? "aurora-postgresql" : "aurora-mysql") : var.engine
  class         = coalesce(var.instance_class, var.use_aurora ? "db.r6g.large" : "db.t4g.medium")
  port          = var.engine == "postgres" ? 5432 : 3306
  params = var.engine == "postgres" ? {
    max_connections = { value = tostring(var.max_connections), apply_method = "pending-reboot" }
    log_statement   = { value = var.log_statement, apply_method = "immediate" }
    work_mem        = { value = tostring(var.work_mem), apply_method = "immediate" }
    } : {
    max_connections  = { value = tostring(var.max_connections), apply_method = "pending-reboot" }
    general_log      = { value = "0", apply_method = "immediate" }
    sort_buffer_size = { value = "262144", apply_method = "immediate" }
  }
}
data "aws_rds_engine_version" "selected" {
  engine       = local.actual_engine
  version      = var.engine_version
  default_only = var.engine_version == null
}
data "aws_subnet" "selected" {
  count = length(var.subnet_ids)
  id    = var.subnet_ids[count.index]
}
locals {
  azs = sort(distinct([for s in data.aws_subnet.selected : s.availability_zone]))
}
resource "aws_db_subnet_group" "main" {
  name       = "${var.name}-subnets"
  subnet_ids = var.subnet_ids
  lifecycle {
    precondition {
      condition     = length(local.azs) >= 2 && alltrue([for s in data.aws_subnet.selected : s.vpc_id == var.vpc_id])
      error_message = "Subnets must be in the selected VPC and span at least two AZs."
    }
  }
}
resource "aws_security_group" "db" {
  name        = "${var.name}-db"
  description = "Database access from explicitly allowed client groups"
  vpc_id      = var.vpc_id
}
resource "aws_vpc_security_group_ingress_rule" "client" {
  count                        = length(var.allowed_security_group_ids)
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = var.allowed_security_group_ids[count.index]
  from_port                    = local.port
  to_port                      = local.port
  ip_protocol                  = "tcp"
}
resource "aws_db_parameter_group" "main" {
  name_prefix = "${var.name}-instance-"
  family      = data.aws_rds_engine_version.selected.parameter_group_family
  dynamic "parameter" {
    for_each = local.params
    content {
      name         = parameter.key
      value        = parameter.value.value
      apply_method = parameter.value.apply_method
    }
  }
  lifecycle {
    create_before_destroy = true
  }
}
resource "aws_rds_cluster_parameter_group" "aurora" {
  count       = var.use_aurora ? 1 : 0
  name_prefix = "${var.name}-cluster-"
  family      = data.aws_rds_engine_version.selected.parameter_group_family
  lifecycle {
    create_before_destroy = true
  }
}
