# AWS Challenge 01 – Documentazione Tecnica
## Deploy EC2 + Nginx con Terraform

---

## 🎯 Obiettivo del Progetto

Dimostrare competenze pratiche nel deployment di infrastruttura cloud su AWS utilizzando Infrastructure as Code (Terraform). Il progetto implementa un web server accessibile pubblicamente che mostra informazioni runtime dell'istanza EC2.

**Tempo impiegato**: 2 ore  
**Cloud Provider**: Amazon Web Services (AWS)  
**Strumenti**: Terraform, GitHub Actions, draw.io

---

## 🏗️ Scelte Tecniche

### 1. Compute: EC2 vs Alternative

**Decisione**: Amazon EC2 con istanza t3.micro

**Motivazione**:
- ✅ Massima aderenza ai requisiti della challenge (EC2 esplicito)
- ✅ Semplicità e velocità di implementazione (2h constraint)
- ✅ Controllo completo sul sistema operativo e configurazione
- ✅ Costo contenuto per ambiente di test (~$8/mese)

**Alternative considerate**:
- **ECS/Fargate**: Più scalabile ma overhead iniziale maggiore
- **Lambda + API Gateway**: Serverless, ma non adatto per web server persistente
- **Lightsail**: Più semplice ma meno flessibile per IaC

### 2. Sistema Operativo: Amazon Linux 2023

**Decisione**: Amazon Linux 2023 (ultima versione stabile)

**Motivazione**:
- ✅ Immagine ufficiale AWS, ottimizzata per EC2
- ✅ Supporto di sicurezza garantito fino al 2028
- ✅ Package manager moderno (dnf/yum)
- ✅ Integrazione nativa con servizi AWS

**Vantaggi tecnici**:
- Kernel aggiornato (6.1)
- Supporto nativo per IMDSv2 (Instance Metadata Service)
- Repository pacchetti ben mantenuti

### 3. Web Server: Nginx

**Decisione**: Nginx come web server

**Motivazione**:
- ✅ Leggero e performante (ideale per t3.micro)
- ✅ Configurazione semplice per use case statico
- ✅ Ampia documentazione e community
- ✅ Facile installazione via package manager

**Configurazione**:
- Porta 80 (HTTP standard)
- Document root: `/usr/share/nginx/html/`
- Service autostart con systemd

### 4. Bootstrap: Cloud-Init (User Data)

**Decisione**: Script bash inline nel User Data

**Motivazione**:
- ✅ Esecuzione automatica al primo boot
- ✅ Idempotente per riavvii futuri
- ✅ Nessuna dipendenza esterna (no Ansible/Chef)
- ✅ Logging automatico in `/var/log/cloud-init-output.log`

**Flusso di bootstrap**:
1. Aggiornamento pacchetti di sistema (`dnf update -y`)
2. Installazione Nginx e jq
3. Enable service per auto-start
4. Recupero metadata da IMDS (169.254.169.254)
5. Generazione dinamica index.html
6. Start del servizio Nginx

### 5. Networking: VPC Default

**Decisione**: Utilizzo della VPC default di AWS

**Motivazione**:
- ✅ Riduce complessità per challenge di 2h
- ✅ Subnet pubbliche già configurate
- ✅ Internet Gateway già presente
- ✅ Routing tables predefinite funzionanti

**Nota per produzione**:
In un ambiente reale, si creerebbe una VPC custom con:
- Subnet pubbliche e private
- NAT Gateway per subnet private
- Network ACLs personalizzate
- VPC Flow Logs per audit

### 6. Infrastructure as Code: Terraform

**Decisione**: Terraform con moduli separati

**Motivazione**:
- ✅ Standard de-facto per IaC multi-cloud
- ✅ State management robusto
- ✅ Modularità e riusabilità
- ✅ Validazione pre-deploy (plan)

**Struttura del codice**:
```
terraform/
├── provider.tf   # AWS provider configuration
├── variables.tf  # Input variables
├── main.tf       # Resources (EC2, SG, data sources)
└── outputs.tf    # Outputs (IP, DNS)
```

**Best practices applicate**:
- Variabili con valori di default sensati
- Data sources per risorse esistenti (VPC, AMI)
- Output chiari per usabilità
- Naming conventions consistenti

---

## 🔒 Sicurezza e Compliance

### 1. Security Group Configuration

**Configurazione attuale**:
```hcl
Ingress:
  - Port 22 (SSH)   → 0.0.0.0/0
  - Port 80 (HTTP)  → 0.0.0.0/0
Egress:
  - All traffic     → 0.0.0.0/0
```

**Analisi rischi**:
- ⚠️ **SSH pubblico**: Espone l'istanza a brute-force attacks
- ⚠️ **HTTP non cifrato**: Traffic intercettabile (no TLS)
- ✅ **Principio minimo**: Solo porte necessarie aperte

**Mitigazioni per produzione**:

1. **SSH limitato**:
   ```hcl
   cidr_blocks = [var.my_ip]  # Es: "93.45.12.34/32"
   ```

2. **SSM Session Manager**:
   - Eliminare porta 22 completamente
   - Accesso tramite AWS Systems Manager
   - Logging centralizzato delle sessioni
   - MFA enforcement possibile

3. **HTTPS con ALB**:
   - Application Load Balancer con TLS termination
   - AWS Certificate Manager per certificati
   - Redirect HTTP → HTTPS automatico

### 2. IAM Permissions (Least Privilege)

**Stato attuale**: Nessun IAM role assegnato all'istanza

**Rischi**:
- ❌ Impossibile usare AWS CLI/SDK in modo sicuro
- ❌ No accesso a Parameter Store, Secrets Manager
- ❌ No logs su CloudWatch senza credenziali

**Implementazione consigliata**:

```hcl
resource "aws_iam_role" "ec2_role" {
  name = "ec2-web-role"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy_attachment" "cloudwatch" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}
```

**Policy minime necessarie**:
- `AmazonSSMManagedInstanceCore`: Per Session Manager
- `CloudWatchAgentServerPolicy`: Per logs e metriche
- Custom policy per accesso specifico a S3/DynamoDB se necessario

### 3. Aggiornamenti e Patching

**Implementazione corrente**:
```bash
dnf update -y  # Al boot
```

**Limitazioni**:
- ⚠️ Solo al primo avvio
- ⚠️ Nessun patch management continuo
- ⚠️ Downtime per updates manuali

**Soluzione produzione**:

1. **AWS Systems Manager Patch Manager**:
   - Patching automatizzato schedulato
   - Maintenance windows configurabili
   - Compliance dashboard
   - Rollback automatico in caso di errore

2. **Golden AMI pipeline**:
   - Build AMI con Packer
   - Hardening e patches pre-applicate
   - Immutable infrastructure pattern
   - Blue/Green deployment

### 4. Logging e Monitoring

**Stato attuale**: Nessun logging centralizzato

**Implementazione futura**:

1. **CloudWatch Logs**:
   ```bash
   # CloudWatch agent per raccolta logs
   /var/log/nginx/access.log → CloudWatch
   /var/log/nginx/error.log  → CloudWatch
   /var/log/cloud-init.log   → CloudWatch
   ```

2. **CloudWatch Metrics**:
   - CPU Utilization
   - Network In/Out
   - Disk Usage
   - Custom metrics (Nginx connections)

3. **Allarmi**:
   - CPU > 80% per 5 minuti
   - StatusCheckFailed
   - Disk usage > 90%
   - HTTP 5xx errors

### 5. Backup e Disaster Recovery

**Non implementato attualmente**

**Best practices**:
- EBS snapshots automatizzati (AWS Backup)
- RPO/RTO definiti (es: RPO 24h, RTO 1h)
- Cross-region backup per DR
- Automation di restore testing

---

## 💰 Analisi dei Costi

### Breakdown mensile (regione eu-west-1)

| Risorsa | Specifica | Costo mensile |
|---------|-----------|---------------|
| **EC2 Instance** | t3.micro (on-demand) | ~$7.50 |
| **EBS Volume** | gp3 8GB | ~$0.80 |
| **Data Transfer** | 1GB gratis, poi $0.09/GB | $0-5 |
| **Elastic IP** | Se non associato a running instance | $3.60 |
| **Total (base)** | | **~$8.30/mese** |

### Ottimizzazioni costi

1. **Savings Plans / Reserved Instances**:
   - 1 anno commitment: ~40% risparmio
   - 3 anni commitment: ~60% risparmio
   - Costo mensile: **~$3.50** (3y RI)

2. **Auto Scaling con Spot Instances**:
   - Spot price: ~70% discount vs on-demand
   - Combinazione on-demand + spot
   - Costo variabile: **$2-8/mese**

3. **Scheduled Scaling**:
   - Stop instance durante ore non lavorative
   - Es: 8am-8pm, 5 giorni/settimana = 50% risparmio
   - Costo mensile: **~$4/mese**

### Costi nascosti da considerare

- ❗ **NAT Gateway**: $32/mese se implementato
- ❗ **ALB**: $16-30/mese base + LCU charges
- ❗ **CloudWatch Logs**: $0.50/GB ingested
- ❗ **Data Transfer**: $0.09/GB oltre 1GB

### Calcolo per ambiente produzione

```
Multi-AZ setup (2 AZ):
- 2x EC2 t3.small (RI 3y):     $30/mese
- ALB:                          $20/mese
- NAT Gateway x2:               $64/mese
- CloudWatch (10GB logs/mese):  $5/mese
- Data Transfer (50GB):         $4.50/mese
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Total produzione:               ~$123.50/mese
```

---

## 📈 Limitazioni e Next Steps

### Limitazioni Architetturali Attuali

#### 1. Single Point of Failure
**Problema**: Istanza singola, nessuna ridondanza
- ❌ Downtime se AZ failure
- ❌ Downtime durante maintenance/patching
- ❌ Nessun failover automatico

**Impatto business**: 
- Availability: ~95-98% (2-3 ore downtime/mese)
- No SLA enterprise possibile

**Soluzione**:
```
┌─────────────┐
│     ALB     │ (Multi-AZ)
└──────┬──────┘
       │
   ┌───┴───┐
   │  ASG  │ (Min: 2, Desired: 2, Max: 4)
   └───┬───┘
       │
  ┌────┴────┐
  │  AZ-1a  │  │  AZ-1b  │
  │ EC2 #1  │  │ EC2 #2  │
  └─────────┘  └─────────┘
```

#### 2. Scalabilità Limitata
**Problema**: Capacità fissa, no auto-scaling

**Conseguenze**:
- 🔴 Traffic spike → overload → downtime
- 🔴 Costi fissi anche con traffic minimo
- 🔴 Scaling manuale lento (5-10 minuti)

**Metriche target**:
- Target Tracking: CPU 50%
- Scale out: +1 instance se CPU > 70% per 2min
- Scale in: -1 instance se CPU < 30% per 5min

#### 3. Configurazione Statica
**Problema**: User Data eseguito solo al boot

**Limitazioni**:
- ❌ Updates configurazione Nginx = re-deploy
- ❌ Nessun configuration management
- ❌ Configuration drift tra istanze

**Soluzioni**:

**A) Golden AMI con Packer**:
```hcl
# packer-template.pkr.hcl
source "amazon-ebs" "nginx" {
  ami_name      = "nginx-golden-{{timestamp}}"
  instance_type = "t3.micro"
  source_ami    = "ami-xxxxx" # AL2023
  
  provisioners = [
    {
      type   = "shell"
      script = "setup-nginx.sh"
    }
  ]
}
```

**B) Configuration Management**:
- Ansible Tower per orchestrazione
- AWS Systems Manager State Manager
- Chef/Puppet per enterprise environments

#### 4. Observability Assente

**Gaps attuali**:
- ❌ No application logs centralizzati
- ❌ No distributed tracing
- ❌ No real-time monitoring
- ❌ No alerting

**Impatto**: Mean Time To Detect (MTTD) alto, debugging difficile

**Implementazione completa**:

```
┌─────────────┐
│  EC2 + App  │
└──────┬──────┘
       │ CloudWatch Agent
       ├─→ Logs → CloudWatch Logs
       ├─→ Metrics → CloudWatch Metrics
       ├─→ Traces → X-Ray
       └─→ Events → EventBridge
              │
         ┌────┴─────┐
         │  Alarms  │ → SNS → Email/Slack
         └──────────┘
```

**Metriche chiave** (SLIs):
- Availability: 99.9% uptime
- Latency: p95 < 200ms, p99 < 500ms
- Error rate: < 0.1%
- Saturation: CPU < 70%, Memory < 80%

---

## 🚀 Roadmap di Evoluzione

### Fase 1: Produzione Base (Week 1-2)

**Obiettivo**: Deploy sicuro e resiliente

**Tasks**:
- [ ] Implementare ALB + Target Group
- [ ] Auto Scaling Group (min: 2)
- [ ] Security Group con IP whitelist per SSH
- [ ] IAM Instance Profile con policies minime
- [ ] CloudWatch Alarms base
- [ ] Backup policy (daily snapshots)

**Deliverables**:
- 99.5% availability SLA
- RTO < 15 minuti
- RPO < 24 ore

### Fase 2: Observability (Week 3)

**Obiettivo**: Visibility completa

**Tasks**:
- [ ] CloudWatch Logs integration
- [ ] Custom metrics (Nginx stats)
- [ ] X-Ray distributed tracing
- [ ] CloudWatch Dashboard
- [ ] SNS alerting con PagerDuty
- [ ] Log analytics con CloudWatch Insights

**Deliverables**:
- MTTD < 5 minuti
- Runbooks automatizzati
- Dashboards executive-level

### Fase 3: CI/CD Avanzato (Week 4)

**Obiettivo**: Deployment automatizzato sicuro

**Pipeline**:
```
GitHub Push
  ↓
Terraform Plan (PR)
  ↓
Manual Approval
  ↓
Packer Build AMI
  ↓
Terraform Apply
  ↓
Blue/Green Deploy
  ↓
Smoke Tests
  ↓
Production Traffic Shift
```

**Tasks**:
- [ ] Golden AMI pipeline con Packer
- [ ] Blue/Green deployment strategy
- [ ] Automated testing (Terratest)
- [ ] Rollback automation
- [ ] Canary deployments (10% → 50% → 100%)

### Fase 4: Containerizzazione (Month 2)

**Obiettivo**: Migrazione a ECS Fargate

**Vantaggi**:
- ✅ Nessuna gestione server
- ✅ Scaling più veloce (secondi vs minuti)
- ✅ Costi ottimizzati (pay per task)
- ✅ Integration nativa con ALB

**Architecture target**:
```
┌──────────────┐
│     ALB      │
└──────┬───────┘
       │
┌──────┴───────┐
│ ECS Service  │
│ (Fargate)    │
├──────────────┤
│ Task Def #1  │ ← ECR Image
│ Task Def #2  │ ← ECR Image
└──────────────┘
```

**Tasks**:
- [ ] Containerize app (Dockerfile)
- [ ] ECR repository setup
- [ ] ECS Cluster + Service
- [ ] Task Definitions con health checks
- [ ] Service Auto Scaling
- [ ] CI/CD con ECR push

### Fase 5: Advanced Features (Month 3+)

**Multi-region deployment**:
- Route53 con latency-based routing
- CloudFront CDN per static assets
- Cross-region replication

**Security hardening**:
- WAF rules (SQL injection, XSS)
- GuardDuty per threat detection
- Security Hub compliance checks
- Secrets Manager per credentials

**Cost optimization**:
- Savings Plans automation
- Spot instance integration
- Resource rightsizing con Compute Optimizer
- Budget alerts e anomaly detection

---

## 📚 Comandi Terraform Principali

### Setup Iniziale

```bash
# 1. Clona repository
git clone <repo-url>
cd aws-challenge-solution

# 2. Configura credenziali AWS (se non già fatto)
aws configure
# Inserisci: Access Key, Secret Key, Region (eu-west-1)

# 3. (Opzionale) Crea una key pair per SSH
aws ec2 create-key-pair \
  --key-name my-keypair \
  --query 'KeyMaterial' \
  --output text > ~/.ssh/my-keypair.pem
chmod 400 ~/.ssh/my-keypair.pem
```

### Deploy Infrastructure

```bash
# Inizializza provider e modules
terraform -chdir=terraform init

# Visualizza piano esecuzione (dry-run)
terraform -chdir=terraform plan

# Con variabili custom
terraform -chdir=terraform plan \
  -var='key_name=my-keypair' \
  -var='aws_region=eu-west-1' \
  -var='instance_type=t3.micro'

# Applica modifiche (richiede conferma)
terraform -chdir=terraform apply

# Apply senza conferma (use con cautela!)
terraform -chdir=terraform apply -auto-approve

# Vedi gli output (IP, DNS)
terraform -chdir=terraform output
```

### Testing e Verifica

```bash
# Ottieni IP pubblico
PUBLIC_IP=$(terraform -chdir=terraform output -raw public_ip)

# Test HTTP
curl http://$PUBLIC_IP

# Output atteso:
# <html>...Instance ID: i-xxxxx...Availability Zone: eu-west-1a...</html>

# Test SSH (se key configurata)
ssh -i ~/.ssh/my-keypair.pem ec2-user@$PUBLIC_IP

# Verifica status Nginx sulla macchina
ssh -i ~/.ssh/my-keypair.pem ec2-user@$PUBLIC_IP \
  'sudo systemctl status nginx'
```

### Gestione State

```bash
# Visualizza state corrente
terraform -chdir=terraform show

# Lista risorse gestite
terraform -chdir=terraform state list

# Dettagli risorsa specifica
terraform -chdir=terraform state show aws_instance.web

# Refresh state (sincronizza con AWS)
terraform -chdir=terraform refresh
```

### Troubleshooting

```bash
# Validate configurazione Terraform
terraform -chdir=terraform validate

# Format code (autofix)
terraform -chdir=terraform fmt

# Format check (CI/CD)
terraform -chdir=terraform fmt -check -recursive

# Log dettagliato
export TF_LOG=DEBUG
terraform -chdir=terraform apply

# Visualizza user data dell'istanza
aws ec2 describe-instance-attribute \
  --instance-id i-xxxxx \
  --attribute userData \
  --query 'UserData.Value' \
  --output text | base64 -d

# Vedi log cloud-init (sulla macchina)
ssh -i ~/.ssh/my-keypair.pem ec2-user@$PUBLIC_IP \
  'sudo cat /var/log/cloud-init-output.log'
```

### Cleanup

```bash
# Distruggi tutte le risorse
terraform -chdir=terraform destroy

# Con variabili
terraform -chdir=terraform destroy \
  -var='key_name=my-keypair' \
  -auto-approve

# Rimuovi state locale (ATTENZIONE!)
# Solo dopo destroy, per reset completo
rm -rf terraform/.terraform terraform/terraform.tfstate*
```

### Workflow Completo Tipo

```bash
# 1. Setup
terraform -chdir=terraform init
terraform -chdir=terraform fmt
terraform -chdir=terraform validate

# 2. Plan & Review
terraform -chdir=terraform plan -out=tfplan

# 3. Apply
terraform -chdir=terraform apply tfplan

# 4. Test
PUBLIC_IP=$(terraform -chdir=terraform output -raw public_ip)
curl -f http://$PUBLIC_IP || echo "FAIL: Server non risponde"

# 5. Cleanup quando finito
terraform -chdir=terraform destroy -auto-approve
```

---

## 🔍 Diagramma Architettura

Il diagramma `architecture.drawio` mostra:

**Componenti core**:
1. Internet (globo) → entry point
2. Security Group (shield) → firewall rules
3. EC2 Instance (server) → compute
4. Nginx → web server su porta 80
5. Metadata → Instance ID + AZ display

**Future improvements evidenziati**:
- Application Load Balancer
- Auto Scaling Group
- Multi-AZ deployment
- ECS/Fargate migration
- CloudWatch monitoring
- SSM Session Manager
- Golden AMI pipeline
- IAM Instance Profile

**File formato**: Draw.io XML (apribile con draw.io o diagrams.net)

---

## ✅ Checklist Completamento Challenge

### Deliverables Richiesti

- [x] **Infrastructure as Code (Terraform)**
  - [x] Security Group (22, 80)
  - [x] EC2 Instance con user data
  - [x] VPC default configuration
  - [x] Outputs (IP, DNS)

- [x] **README Completo**
  - [x] Comandi init/plan/apply/destroy
  - [x] Variabili documentate
  - [x] Quick start guide
  - [x] Troubleshooting tips

- [x] **Diagramma Architettura**
  - [x] Formato draw.io
  - [x] Flusso Internet → SG → EC2
  - [x] Note su HA/Scaling futuri

- [x] **Documentazione (questo file)**
  - [x] Scelte tecniche giustificate
  - [x] Analisi sicurezza (least privilege)
  - [x] Breakdown costi
  - [x] Miglioramenti futuri dettagliati

- [x] **Extra: CI/CD Pipeline**
  - [x] GitHub Actions workflow
  - [x] terraform fmt check
  - [x] terraform validate
  - [x] Trigger su PR e push

### Testing Effettuato

- [x] Terraform validate passa
- [x] Terraform fmt check passa
- [x] EC2 accessibile su porta 80
- [x] Pagina mostra Instance ID
- [x] Pagina mostra Availability Zone
- [x] SSH funzionante (se key configurata)
- [x] Nginx service running

---

## 📞 Supporto e Risorse

### Documentazione Ufficiale
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [AWS EC2 User Guide](https://docs.aws.amazon.com/ec2/)
- [Amazon Linux 2023 Docs](https://docs.aws.amazon.com/linux/al2023/)
- [Nginx Documentation](https://nginx.org/en/docs/)

### Tools Utili
- [draw.io](https://app.diagrams.net/) - Per diagrammi
- [Terraform Docs](https://terraform-docs.io/) - Auto-generazione docs
- [TFLint](https://github.com/terraform-linters/tflint) - Linting Terraform
- [Terratest](https://terratest.gruntwork.io/) - Testing infra

### Community
- [AWS re:Post](https://repost.aws/)
- [Terraform Community Forum](https://discuss.hashicorp.com/c/terraform-core/)
- [r/Terraform](https://reddit.com/r/Terraform)

---

## 🎓 Conclusioni

Questo progetto dimostra competenze fondamentali per un ruolo DevOps/Cloud Engineer:

**Competenze tecniche**:
✅ Infrastructure as Code (Terraform)  
✅ Cloud computing (AWS EC2, VPC, Security Groups)  
✅ Linux system administration  
✅ Automation (User Data, cloud-init)  
✅ CI/CD (GitHub Actions)  

**Soft skills**:
✅ Problem solving sotto time constraint  
✅ Documentazione tecnica chiara  
✅ Trade-off analysis (costi vs features)  
✅ Security awareness  
✅ Future-thinking (scalability, HA)  

**Mindset**:
✅ Pragmatismo: soluzioni semplici che funzionano  
✅ Production-ready thinking: considerare HA, monitoring, sicurezza  
✅ Continuous improvement: roadmap di evoluzione chiara  

---

**Documento creato per**: AWS Mock Challenge 01  
**Data**: Novembre 2025  
**Versione**: 1.0  
**Status**: ✅ Challenge completata con successo
