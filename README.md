# AWS Challenge 01 – EC2 + Nginx

## 📋 Panoramica

Questo progetto implementa un deployment semplice ma completo di un web server Nginx su AWS EC2, utilizzando Infrastructure as Code (Terraform). L'istanza serve una pagina HTML che mostra dinamicamente l'Instance ID e l'Availability Zone.

**Tempo di completamento stimato:** 2 ore  
**Livello:** Entry/Mid Level  

## 🏗️ Architettura

```
Internet
   ↓
Security Group (22, 80)
   ↓
EC2 Instance (Amazon Linux 2023)
   └── Nginx (porta 80)
       └── index.html (dinamico con metadata)
```

## 🎯 Obiettivi della Challenge

- [x] Deploy EC2 con Security Group (porte 22 e 80 aperte)
- [x] User Data script per installazione automatica di Nginx
- [x] Pagina web con Instance ID e Availability Zone
- [x] Infrastructure as Code con Terraform
- [x] CI/CD pipeline per validazione
- [x] Documentazione completa

## 🚀 Quick Start

### Prerequisiti

- [Terraform](https://www.terraform.io/downloads) >= 1.6.0
- AWS CLI configurato con credenziali valide
- (Opzionale) Una key pair EC2 esistente per SSH

### Deploy

```bash
# 1. Inizializza Terraform
terraform -chdir=terraform init

# 2. Verifica il piano di esecuzione
terraform -chdir=terraform plan

# 3. (Opzionale) Con una key pair specifica
terraform -chdir=terraform plan -var='key_name=tua-chiave'

# 4. Applica le modifiche
terraform -chdir=terraform apply

# 5. Ottieni l'URL del server
terraform -chdir=terraform output public_dns
```

### Test

Una volta completato il deploy, visita l'URL fornito dall'output:

```bash
# Ottieni l'IP pubblico
PUBLIC_IP=$(terraform -chdir=terraform output -raw public_ip)

# Testa il server
curl http://$PUBLIC_IP
```

Dovresti vedere una pagina HTML con:
- ✅ Instance ID
- ✅ Availability Zone

### Cleanup

```bash
# Distruggi tutte le risorse create
terraform -chdir=terraform destroy
```

## 📂 Struttura del Progetto

```
.
├── terraform/
│   ├── main.tf          # Risorse principali (EC2, SG, VPC)
│   ├── variables.tf     # Variabili input
│   ├── outputs.tf       # Output (IP, DNS)
│   └── provider.tf      # Configurazione provider AWS
├── .github/
│   └── workflows/
│       └── ci.yml       # Pipeline CI per validazione
├── diagram/
│   └── architecture.drawio  # Diagramma architettura
├── docs/
│   └── solution-outline.md  # Spiegazione dettagliata
└── README.md            # Questo file
```

## ⚙️ Variabili

| Nome | Descrizione | Default | Obbligatoria |
|------|-------------|---------|--------------|
| `aws_region` | Regione AWS per il deploy | `eu-west-1` | No |
| `instance_type` | Tipo di istanza EC2 | `t3.micro` | No |
| `key_name` | Nome della key pair per SSH | `null` | No |

### Esempio con file tfvars

Crea un file `terraform/terraform.tfvars`:

```hcl
aws_region    = "eu-west-1"
instance_type = "t3.micro"
key_name      = "my-key-pair"
```

Poi esegui:

```bash
terraform -chdir=terraform apply
```

## 🔒 Sicurezza

### Implementato

- ✅ Security Group con regole minime (22, 80)
- ✅ Aggiornamenti automatici al boot (`dnf update -y`)
- ✅ Egress rule per permettere download pacchetti

### Miglioramenti Consigliati per Produzione

- 🔐 **SSH limitato**: Restrizione porta 22 solo al proprio IP
- 🔐 **SSM Session Manager**: Eliminare la necessità di SSH pubblico
- 🔐 **IAM Instance Profile**: Aggiungere ruolo con policy least-privilege
- 🔐 **HTTPS**: Implementare TLS con ALB e Certificate Manager
- 🔐 **WAF**: Web Application Firewall per protezione layer 7
- 🔐 **Secrets Manager**: Gestione sicura di credenziali

## 💰 Costi Stimati

**Setup base** (regione eu-west-1):
- EC2 t3.micro: ~$0.0104/ora (~$7.50/mese)
- EBS gp3 8GB: ~$0.80/mese
- Traffico: primo 1GB gratis, poi $0.09/GB

**Totale stimato:** ~$8-10/mese per ambiente di test

> ⚠️ **Nota**: Ricorda di eseguire `terraform destroy` quando non serve più per evitare costi inutili!

## 🎓 Cosa Ho Imparato

Questa challenge dimostra competenze in:

1. **Infrastructure as Code**: Terraform per gestione risorse AWS
2. **Cloud Computing**: Deploy su EC2, networking, security groups
3. **Automation**: User Data per bootstrap automatizzato
4. **DevOps**: CI/CD con GitHub Actions
5. **Sicurezza**: Comprensione dei principi di least privilege
6. **Documentazione**: README professionale e diagrammi

## 🔄 Next Steps / Miglioramenti Futuri

### Alta Disponibilità
- [ ] Application Load Balancer (ALB) su multi-AZ
- [ ] Auto Scaling Group con health checks
- [ ] Database RDS con read replicas

### Containerizzazione
- [ ] Migrazione a ECS Fargate
- [ ] ECR per gestione immagini Docker
- [ ] Task definitions con HealthChecks

### Observability
- [ ] CloudWatch Logs per application logs
- [ ] CloudWatch Metrics e Dashboard
- [ ] Allarmi su CPU, memoria, status check
- [ ] X-Ray per distributed tracing

### CI/CD Avanzato
- [ ] Pipeline di build per AMI custom (Packer)
- [ ] Blue/Green deployment
- [ ] Canary deployment con ALB weight routing
- [ ] Automated testing (Terratest)

### Configurazione
- [ ] Golden AMI con Nginx pre-configurato
- [ ] Ansible per configuration management
- [ ] Parameter Store per configurazioni
- [ ] Secrets Manager per credenziali

## 📚 Risorse Utili

- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Amazon Linux 2023 User Guide](https://docs.aws.amazon.com/linux/al2023/)
- [AWS Security Best Practices](https://docs.aws.amazon.com/security/)
- [Nginx Documentation](https://nginx.org/en/docs/)

## 🤝 Contributi

Suggerimenti e miglioramenti sono benvenuti! Apri una issue o una pull request.

## 📝 Licenza

Questo progetto è rilasciato sotto licenza MIT.

---

**Autore**: Completamento AWS Challenge 01  
**Data**: Novembre 2025  
**Status**: ✅ Completato
