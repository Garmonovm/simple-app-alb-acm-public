# Lab 
## Task
Create a app in public with Inbound/Outbound traffic is restricted to only what's necessary

## Architecture
![Architecture Diagram](Simple_app.drawio.png)

- Default VPC 
- 3 Security Groups (ALB, App, MySQL) — no default egress, all rules explicit
- ALB with ACM wildcard cert (*.trussardi.click)
- 2 EC2 instances: App (nginx) + MySQL (MariaDB)
- Route53 record: app-lab.trussardiops.click for ALB

**Security Model:**
- ALB only accepts from allowed_ips, only talks to App SG
- App only accepts from ALB, only talks to MySQL SG
- MySQL only accepts from App, only outbound for DNS/HTTPS


## Improvements
### 1. Don't Use Public IPs (This is POC Only)
**Current**: EC2s have public IPs assigned
**Improvement**: Move EC2s to private subnets, use NAT Gateway for outbound internet access
- EC2s cannot be reached directly from internet
- Still can download packages via NAT Gateway

### 2. Use AWS Network Firewall for DNS Traffic Control
**Current**: DNS egress allows 0.0.0.0/0 (any server can be contacted from app)
**Improvement**: Network Firewall with domain allowlist:
- Allow only specific DNS domains needed by app
- Block malicious domains automatically
- Prevent data exfiltration through DNS
- Inspect all HTTPS traffic (TLS SNI) and block unexpected domains
**Cost**: ~$100+/month
