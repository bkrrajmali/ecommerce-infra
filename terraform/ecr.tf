# One image repository for each part of the app: ecommerce/catalog, ecommerce/orders, ecommerce/web
module "ecr" {
  source   = "git::https://github.com/bkrrajmali/aws-terraform-modules.git//modules/ecr?ref=v1.3.0"
  for_each = toset(["catalog", "orders", "web"])

  name             = "${var.name}/${each.value}"
  keep_last_images = 10
}
