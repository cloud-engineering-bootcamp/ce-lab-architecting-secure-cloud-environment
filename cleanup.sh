#!/bin/bash

set -e

echo "======================================"
echo " AWS Lab M8-08 Cleanup"
echo "======================================"

# Check required variables
if [ -z "$INSTANCE_ID" ]; then
    echo "ERROR: INSTANCE_ID is not set."
    exit 1
fi

if [ -z "$SG_ID" ]; then
    echo "ERROR: SG_ID is not set."
    exit 1
fi

if [ -z "$VPC_ID" ]; then
    echo "ERROR: VPC_ID is not set."
    exit 1
fi

if [ -z "$TRAIL_BUCKET" ]; then
    echo "ERROR: TRAIL_BUCKET is not set."
    exit 1
fi

echo ""
echo "Using:"
echo "INSTANCE_ID=$INSTANCE_ID"
echo "SG_ID=$SG_ID"
echo "VPC_ID=$VPC_ID"
echo "TRAIL_BUCKET=$TRAIL_BUCKET"
echo ""

# --------------------------------------
# 1. Terminate EC2 instance
# --------------------------------------

echo "1. Terminating EC2 instance..."

aws ec2 terminate-instances \
  --instance-ids "$INSTANCE_ID"

aws ec2 wait instance-terminated \
  --instance-ids "$INSTANCE_ID"

echo "EC2 instance terminated."

# --------------------------------------
# 2. Delete EC2 key pair
# --------------------------------------

echo "2. Deleting EC2 key pair..."

aws ec2 delete-key-pair \
  --key-name "lab-m8-08-key"

rm -f lab-m8-08-key.pem

echo "Key pair deleted."

# --------------------------------------
# 3. Delete Security Group
# --------------------------------------

echo "3. Deleting security group..."

aws ec2 delete-security-group \
  --group-id "$SG_ID"

echo "Security group deleted."

# --------------------------------------
# 4. Stop and delete CloudTrail
# --------------------------------------

echo "4. Stopping CloudTrail..."

aws cloudtrail stop-logging \
  --name "lab-m8-08-security-trail"

aws cloudtrail delete-trail \
  --name "lab-m8-08-security-trail"

echo "CloudTrail deleted."

# --------------------------------------
# 5. Empty and delete CloudTrail S3 bucket
# --------------------------------------

echo "5. Emptying CloudTrail S3 bucket..."

aws s3 rm "s3://$TRAIL_BUCKET" \
  --recursive

echo "Deleting CloudTrail S3 bucket..."

aws s3api delete-bucket \
  --bucket "$TRAIL_BUCKET"

echo "CloudTrail S3 bucket deleted."

# --------------------------------------
# 6. Delete VPC Flow Log
# --------------------------------------

echo "6. Finding VPC Flow Log..."

FLOW_LOG_ID=$(aws ec2 describe-flow-logs \
  --filter "Name=resource-id,Values=$VPC_ID" \
  --query "FlowLogs[0].FlowLogId" \
  --output text)

if [ "$FLOW_LOG_ID" != "None" ] && [ -n "$FLOW_LOG_ID" ]; then

    echo "Found Flow Log: $FLOW_LOG_ID"

    aws ec2 delete-flow-logs \
      --flow-log-ids "$FLOW_LOG_ID"

    echo "VPC Flow Log deleted."

else

    echo "No VPC Flow Log found."

fi

# --------------------------------------
# 7. Delete CloudWatch Logs group
# --------------------------------------

echo "7. Deleting CloudWatch Logs group..."

aws logs delete-log-group \
  --log-group-name "/aws/vpc/flow-logs"

echo "CloudWatch Logs group deleted."

# --------------------------------------
# 8. Delete IAM inline policy
# --------------------------------------

echo "8. Deleting IAM inline policy..."

aws iam delete-role-policy \
  --role-name "lab-m8-08-vpc-flow-logs-role" \
  --policy-name "vpc-flow-logs-cloudwatch"

echo "IAM inline policy deleted."

# --------------------------------------
# 9. Delete IAM role
# --------------------------------------

echo "9. Deleting IAM role..."

aws iam delete-role \
  --role-name "lab-m8-08-vpc-flow-logs-role"

echo "IAM role deleted."

# --------------------------------------
# Complete
# --------------------------------------

echo ""
echo "======================================"
echo " Cleanup complete!"
echo "======================================"
