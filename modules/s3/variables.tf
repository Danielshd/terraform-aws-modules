variable "bucket_name" {
  description = "S3 bucket name"
  type        = string
}

variable "noncurrent_version_days" {
  description = "Days to keep old object versions before they expire"
  type        = number
  default     = 30
}
