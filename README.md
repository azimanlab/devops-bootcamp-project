# DevOps Bootcamp Final Project

End-to-end AWS infrastructure provisioning, automated configuration management, containerized application deployment, Prometheus + Grafana monitoring, and secure HTTPS exposure via Cloudflare DNS and Cloudflare Tunnel.

## Live URLs

| Resource | URL |
|---|---|
| **Web Application (Ship)** | <https://web.tukangcloud.my> |
| **Monitoring Dashboard (Grafana)** | <https://monitoring.tukangcloud.my> |
| **Public GitHub Repository** | <https://github.com/azimanlab/devops-bootcamp-project> |
| **Documentation (GitHub Pages)** | <https://docs.tukangcloud.my> |

---

## Architecture Overview

```text
                                 Internet Users
                                       |
                     +-----------------+-----------------+
                     |                                   |
        https://web.tukangcloud.my          https://monitoring.tukangcloud.my
             (Cloudflare Proxy,                  (Cloudflare Zero Trust
              SSL/TLS Flexible)                     Tunnel — Outbound Only)
                     |                                   ^
                     v                                   |
  +==================|===================================|==================+
  | AWS Region: ap-southeast-1 — devops-vpc (10.0.0.0/24)                   |
  |                                                      |                  |
  |  +---------------------------------+   +-------------|---------------+  |
  |  | devops-public-subnet            |   | devops-private-subnet       |  |
  |  | 10.0.0.0/25                     |   | 10.0.0.128/25               |  |
  |  | Route: 0.0.0.0/0 -> devops-igw  |   | Route: 0.0.0.0/0 -> NAT     |  |
  |  |                                 |   |                             |  |
  |  |  +---------------------------+  |   |  +-----------------------+  |  |
  |  |  | devops-web-server         |  |   |  | devops-ansible-       |  |  |
  |  |  | 10.0.0.5 (EIP attached)   |<------- | controller (10.0.0.135)  |  |
  |  |  | SG: devops-public-sg      |  | SSH  | SSH -> web & monitor  |  |  |
  |  |  |  - Ship container (:80)   |  | :22  | Builds & pushes ECR   |  |  |
  |  |  |  - node_exporter (:9100)  |<----+   +-----------------------+  |  |
  |  |  +---------------------------+  |  |                              |  |
  |  |                                 |  |   +-----------------------+  |  |
  |  |  +---------------------------+  |  |   | devops-monitoring-    |  |  |
  |  |  | devops-ngw (NAT Gateway)  |<--------| server (10.0.0.136)   |--+  |
  |  |  | + EIP #1                  |  | 9100 | SG: devops-private-sg |     |
  |  |  +---------------------------+  |      |  - Prometheus (:9090) |     |
  |  +---------------------------------+      |  - Grafana (:3000)    |     |
  |                                           |  - cloudflared        |     |
  |  All 3 EC2 instances use SSM Session      +-----------------------+     |
  |  Manager + IAM Instance Profiles.                                       |
  +=========================================================================+
```

## Repository Structure

```text
devops-bootcamp-project/
├── .github/
│   └── workflows/
│       ├── pages.yml             # CI/CD: builds README.md -> GitHub Pages (docs.tukangcloud.my)
│       └── terraform-check.yml   # CI: terraform fmt -check & terraform validate
├── app/
│   ├── Dockerfile                # Multi-stage build (node:22-alpine -> nginx:stable-alpine)
│   ├── .dockerignore
│   └── ...                       # Ship web app source (Infratify/ship @ b7943d6)
├── terraform/
│   ├── providers.tf              # Terraform >= 1.15, hashicorp/aws ~> 6.75
│   ├── backend.tf                # Remote S3 state with native lockfile
│   ├── variables.tf              # Region, CIDRs, instance type, static private IPs
│   ├── network.tf                # VPC, 2 subnets, IGW, NAT Gateway + EIP, route tables
│   ├── security.tf               # devops-public-sg & devops-private-sg
│   ├── iam.tf                    # SSM + ECR IAM roles & instance profiles
│   ├── compute.tf                # 3 Ubuntu 24.04 t3.small EC2 + Web EIP association
│   └── outputs.tf                # Web URLs, instance IDs, copy-paste SSM commands
├── ansible/
│   ├── ansible.cfg               # Default inventory & SSH settings
│   ├── inventory.yml             # Private IPs grouped into webservers & monitoring
│   ├── group_vars/all.yml        # Shared vars (ubuntu user, ECR URI, pinned image tag)
│   ├── requirements.yml          # geerlingguy.docker, community.docker, prometheus.prometheus
│   ├── site.yml                  # Master idempotent playbook
│   ├── playbook-exporter.yml     # Installs node_exporter on web server (:9100)
│   ├── playbook-monitoring.yml   # Deploys Prometheus + Grafana + cloudflared stack
│   ├── compose.yml               # Docker Compose stack for monitoring server
│   └── prometheus.yml            # Scrape configs (prometheus + web-node 10.0.0.5:9100)
├── docs/
│   └── images/                   # Verification screenshots per phase
├── .gitignore                    # Blocks .tfstate, .env, private keys, secrets
└── README.md
```

---

## Phase 1 — Infrastructure Provisioning (Terraform)

All AWS infrastructure is provisioned declaratively in `ap-southeast-1` using Terraform `>= 1.15` and `hashicorp/aws ~> 6.75`, with remote state stored in an S3 bucket with versioning and native state locking (`use_lockfile = true`).

### Network & Compute Layout

| Component | Name | Details |
|---|---|---|
| VPC | `devops-vpc` | `10.0.0.0/24` (DNS hostnames enabled) |
| Public Subnet | `devops-public-subnet` | `10.0.0.0/25` → `devops-public-route` (`0.0.0.0/0` → `devops-igw`) |
| Private Subnet | `devops-private-subnet` | `10.0.0.128/25` → `devops-private-route` (`0.0.0.0/0` → `devops-ngw`) |
| NAT Gateway | `devops-ngw` | Deployed in public subnet with dedicated Elastic IP (`devops-ngw-eip`, `depends_on = [aws_internet_gateway.igw]`) |
| Web Server | `devops-web-server` | `t3.small` Ubuntu 24.04, `10.0.0.5`, Elastic IP (`devops-web-eip` + `aws_eip_association`), SSM + ECR ReadOnly |
| Ansible Controller | `devops-ansible-controller` | `t3.small` Ubuntu 24.04, `10.0.0.135`, private subnet, SSM + ECR access |
| Monitoring Server | `devops-monitoring-server` | `t3.small` Ubuntu 24.04, `10.0.0.136`, private subnet, SSM only |

### Security Groups

| Security Group | Inbound Rules | Outbound |
|---|---|---|
| `devops-public-sg` | TCP `80` from `0.0.0.0/0`, TCP `9100` from `10.0.0.136/32`, TCP `22` from `10.0.0.0/24` | All outbound |
| `devops-private-sg` | TCP `22` from `10.0.0.0/24` (no inbound internet access) | All outbound |

### Provisioning Commands

```bash
cd terraform
terraform init
terraform fmt -check
terraform validate
terraform plan
terraform apply
```

All three EC2 instances register online in AWS Systems Manager Session Manager (`aws ssm start-session --target <instance-id> --region ap-southeast-1`), confirming both IAM instance profiles and private-subnet outbound connectivity via the NAT Gateway.

---

## Phase 2 — Configuration Management & App Deployment (Ansible + Docker + ECR)

All configuration management runs **from the Ansible controller (`10.0.0.135`)** over private VPC IPs (`10.0.0.5` and `10.0.0.136`).

### Key Implementation Details

1. **Multi-Stage Dockerfile (`app/Dockerfile`):**
   - Stage 1 (`node:22-alpine`): runs `npm ci`, `npm test`, and `npm run build` to produce the static Vite bundle.
   - Stage 2 (`nginx:stable-alpine`): copies only `/app/dist/` into `/usr/share/nginx/html/`, keeping the final image lightweight and exposing port `80`.
2. **Private Amazon ECR Push (IAM Role Auth):**
   - Image built and pushed from the controller using its EC2 IAM role (no static AWS access keys) with pinned commit SHA tag `b7943d6`:
     `964291632888.dkr.ecr.ap-southeast-1.amazonaws.com/devops-bootcamp/final-project-aziman:b7943d6`.
3. **Ansible Automation (`ansible/site.yml`):**
   - Installs Docker on all managed hosts via Galaxy role `geerlingguy.docker` (`state: present` for idempotency).
   - Fetches temporary ECR credentials on the controller and logs in on the web server using `community.docker.docker_login`.
   - Deploys container `ship-web` on port `80:80` using `community.docker.docker_container` (FQCN modules throughout) and verifies HTTP `200` health on `http://127.0.0.1:80/`.

### Execution & Validation

```bash
cd ~/devops-bootcamp-project/ansible
ansible-galaxy install -r requirements.yml
ansible-inventory --graph
ansible all -m ping
ansible-playbook site.yml --syntax-check
ansible-playbook site.yml
ansible-playbook site.yml
```

### Verification Screenshots

**Inventory graph & SSH connectivity check (`ansible all -m ping`):**

![Ansible inventory graph and ping](docs/images/phase2-ansible-ping.png)

**Second playbook run proving idempotency (`changed=0`, `failed=0` across all hosts):**

![Ansible idempotent second run changed=0](docs/images/phase2-ansible-idempotent.png)

---

## Phase 3 — Monitoring Stack (node_exporter + Prometheus + Grafana)

Monitoring is fully automated through Ansible (`playbook-exporter.yml` and `playbook-monitoring.yml`, imported by `site.yml`).

### Stack Design

- **Web Server (`10.0.0.5`):** Runs `node_exporter` on port `9100` via `prometheus.prometheus.node_exporter`, reachable exclusively from `10.0.0.136/32`.
- **Monitoring Server (`10.0.0.136`):** Runs Docker Compose (`community.docker.docker_compose_v2`) in `/opt/monitoring`:
  - `prometheus` (`prom/prometheus:v3.2.1`): binds `127.0.0.1:9090:9090`, mounts `prometheus.yml` as a **read-only bind mount (`:ro`)**, scrapes `localhost:9090` (`prometheus`) and `10.0.0.5:9100` (`web-node`, label `server=web`) every `15s`.
  - Configuration is validated with `promtool check config` before starting, and an Ansible handler restarts Prometheus when `prometheus.yml` changes.
  - `grafana` (`grafana/grafana-oss:11.5.2`): binds `127.0.0.1:3000:3000`, persists state in the named volume `grafana-data`, and reads `GRAFANA_ADMIN_PASSWORD` from an untracked `/opt/monitoring/.env` file (`chmod 600`).
  - Grafana connects to Prometheus using the internal Docker Compose service name **`http://prometheus:9090`** and uses the **Node Exporter Full (ID `1860`)** dashboard.

### Verification Screenshots

**Prometheus Targets (`prometheus` and `web-node` both UP):**

![Prometheus targets UP](docs/images/phase3-prometheus-targets.png)

**Prometheus query `node_cpu_seconds_total` returning web server metrics:**

![Prometheus node_cpu_seconds_total query](docs/images/phase3-prometheus-query.png)

**Grafana Node Exporter Full (ID 1860) showing CPU, Memory, Network, and Disk:**

![Grafana Node Exporter Full dashboard](docs/images/phase3-grafana-dashboard.png)

---

## Phase 4 — Domain & Secure Access (Cloudflare DNS + Tunnel)

1. **Web Application (`https://web.tukangcloud.my`):**
   - Cloudflare DNS `A` record points `web.tukangcloud.my` → `18.138.112.206` (Proxied ON) with SSL/TLS mode set to **Flexible**.
2. **Monitoring Dashboard (`https://monitoring.tukangcloud.my`):**
   - Exposed via a remotely-managed **Cloudflare Tunnel** (`devops-monitoring`) running `cloudflare/cloudflared` inside `/opt/monitoring/compose.yml`.
   - Public hostname routes `https://monitoring.tukangcloud.my` → `http://grafana:3000` over the internal Docker Compose network.
   - `cloudflared` establishes **outbound-only** connections through the NAT Gateway (`devops-ngw`). The monitoring server has **no public IP** and **zero inbound internet ports**.
   - `CLOUDFLARE_TUNNEL_TOKEN` is stored exclusively in `/opt/monitoring/.env` on the server and never committed to Git.

### Verification Screenshots

**Cloudflare Tunnel `devops-monitoring` Healthy with active route:**

![Cloudflare Tunnel Healthy](docs/images/phase4-cloudflare-tunnel.png)

**Live Ship application over HTTPS (`https://web.tukangcloud.my`):**

![Web app live over HTTPS](docs/images/phase4-web-https.png)

**Live Grafana dashboard over HTTPS (`https://monitoring.tukangcloud.my`):**

![Grafana live over HTTPS](docs/images/phase4-grafana-https.png)

---

## Phase 5 — Documentation & GitHub Pages CI/CD

Documentation is automatically built and published via GitHub Actions ([`.github/workflows/pages.yml`](.github/workflows/pages.yml)):

- Triggers on every push to `main` (or manual `workflow_dispatch`).
- Converts `README.md` into a styled HTML site with `pandoc` and copies `docs/images/`.
- Publishes to GitHub Pages using `actions/configure-pages@v5`, `actions/upload-pages-artifact@v4`, and `actions/deploy-pages@v4`.

---

## Additional Automation & Custom Domain

1. **Terraform Format & Validate CI:**
   - Automated via [`.github/workflows/terraform-check.yml`](.github/workflows/terraform-check.yml) on every pull request and push touching `terraform/`.
   - Runs `terraform fmt -check -recursive`, `terraform init -backend=false`, and `terraform validate` using Terraform `1.17.3`.
2. **GitHub Pages on Custom Domain:**
   - Published over HTTPS at <https://docs.tukangcloud.my> via Cloudflare `CNAME` (`docs` → `azimanlab.github.io`) and `site/CNAME` generated in [`.github/workflows/pages.yml`](.github/workflows/pages.yml).

---

## Security & Cost Hygiene

- **No committed secrets:** `.gitignore` excludes `.tfstate`, `.tfvars`, `.env`, SSH private keys, and tunnel tokens.
- **IAM roles over access keys:** EC2 instances authenticate to SSM and ECR strictly via attached IAM instance profiles.
- **Post-review cleanup:** Remember to run `terraform destroy`,  after the final review on 14 December to stop ongoing charges from EC2 instances, NAT Gateway, and Elastic IPs.
