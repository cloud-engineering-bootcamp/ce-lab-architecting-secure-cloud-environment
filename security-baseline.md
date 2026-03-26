# AWS Security Baseline — Verification Report

**Date:** 2026-03-26T15:38:00Z
**Engineer:** rizwan
**Account ID:** 677746514416
**Region:** us-east-1

---

## Controls Implemented

| Control | Description | Status | Command to Verify |
|---|---|---|---|
| Least-privilege SG | SSH from 91.35.29.103/32 only | ✅ Active | `aws ec2 describe-security-groups --group-ids sg-0d8942892fe5ecfa3` |
| VPC Flow Logs | ALL traffic captured to CloudWatch | ✅ Active | `aws ec2 describe-flow-logs` |
| EBS encryption by default | New volumes auto-encrypted | ✅ Enabled | `aws ec2 get-ebs-encryption-by-default` |
| CloudTrail | All API calls logged to S3 | ✅ Logging | `aws cloudtrail get-trail-status --name lab-m8-08-security-trail` |

---

## Resources Created

- Security Group: sg-0d8942892fe5ecfa3
- VPC: vpc-0402c33b80206e1e2 (default, created for lab)
- VPC Flow Logs: /aws/vpc/flow-logs (CloudWatch), Flow Log ID: fl-0329c3569b96665d6
- IAM Role: lab-m8-08-vpc-flow-logs-role
- CloudTrail: lab-m8-08-security-trail → s3://cloudtrail-logs-677746514416-1774539281
- EC2 Instance: i-017c938539c3db249 (13.220.136.70)
- EBS Volume: vol-0b2ef15bb6dac45cc (encrypted)

---

## Test Results

- SSH connection to EC2 instance: ✅ Ready (connect with `ssh -i bootcamp-week2-key.pem ec2-user@13.220.136.70`)
- ACCEPT events visible in VPC Flow Logs: ✅ Confirmed (eni-01624d52d9aa498a1)
- RunInstances event visible in CloudTrail: ✅ Confirmed (user: rizwan, 2026-03-26T16:35:33)
- EBS volume on instance is encrypted: ✅ Confirmed (Encrypted: true)

---

## Security Design Decisions

| Decision | Rationale |
|---|---|
| SSH restricted to /32 | Least-privilege: no wider than necessary |
| ALL traffic type in Flow Logs | Capture both accepted and rejected traffic for full visibility |
| Multi-region trail | CloudTrail covers all regions, not just the one you're working in |
| 30-day log retention | Balance between cost and forensic investigation windows |
| t3.micro instance type | t2.micro not eligible in this account; t3.micro is equivalent |
