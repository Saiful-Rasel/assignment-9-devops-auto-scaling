import boto3

bucket = "bmi-backend-cicd-dev-artifacts-949502931402"

s3 = boto3.resource("s3", region_name="ap-south-1")
bucket_obj = s3.Bucket(bucket)

print(f"Deleting all objects and versions from {bucket}...")

# Delete all objects, versions and delete markers.
bucket_obj.object_versions.delete()

print("All objects and versions deleted.")

# Delete the bucket itself.
bucket_obj.delete()

print(f"SUCCESS: Bucket {bucket} deleted.")
