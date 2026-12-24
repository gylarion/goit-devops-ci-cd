resource "aws_rds_cluster" "main" {
  count                           = var.use_aurora ? 1 : 0
  cluster_identifier              = var.name
  engine                          = local.actual_engine
  engine_version                  = data.aws_rds_engine_version.selected.version
  database_name                   = var.database_name
  master_username                 = var.master_username
  manage_master_user_password     = true
  port                            = local.port
  storage_encrypted               = true
  db_subnet_group_name            = aws_db_subnet_group.main.name
  vpc_security_group_ids          = [aws_security_group.db.id]
  db_cluster_parameter_group_name = aws_rds_cluster_parameter_group.aurora[0].name
  backup_retention_period         = var.backup_retention_period
  deletion_protection             = var.deletion_protection
  skip_final_snapshot             = var.skip_final_snapshot
  final_snapshot_identifier       = var.skip_final_snapshot ? null : "${var.name}-final"
  copy_tags_to_snapshot           = true
}
resource "aws_rds_cluster_instance" "writer" {
  count                   = var.use_aurora ? 1 : 0
  identifier              = "${var.name}-writer"
  cluster_identifier      = aws_rds_cluster.main[0].id
  engine                  = aws_rds_cluster.main[0].engine
  engine_version          = aws_rds_cluster.main[0].engine_version
  instance_class          = local.class
  db_subnet_group_name    = aws_db_subnet_group.main.name
  db_parameter_group_name = aws_db_parameter_group.main.name
  availability_zone       = local.azs[0]
  publicly_accessible     = false
}
resource "aws_rds_cluster_instance" "reader" {
  count                   = var.use_aurora && var.multi_az ? 1 : 0
  identifier              = "${var.name}-reader"
  cluster_identifier      = aws_rds_cluster.main[0].id
  engine                  = aws_rds_cluster.main[0].engine
  engine_version          = aws_rds_cluster.main[0].engine_version
  instance_class          = local.class
  db_subnet_group_name    = aws_db_subnet_group.main.name
  db_parameter_group_name = aws_db_parameter_group.main.name
  availability_zone       = local.azs[1]
  publicly_accessible     = false
  depends_on              = [aws_rds_cluster_instance.writer]
}
