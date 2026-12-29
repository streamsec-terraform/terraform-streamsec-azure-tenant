resource "terraform_data" "wait" {
  provisioner "local-exec" {
    command = "sleep 1"
  }
}
