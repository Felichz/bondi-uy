#!/usr/bin/env bash
# One-time setup of Google Cloud for OTP (docs/backend.md). Needs gcloud,
# logged in (`gcloud auth login`), and a billing account with a card.
#
#   PROJECT=bondiuy-otp BILLING=XXXXXX-XXXXXX-XXXXXX bash backend/otp/setup-gcp.sh
#
# Writes two keys to ./keys/ (kept out of git; delete them after copying):
#   deployer.json  -> GitHub secret GCP_SA_KEY (builds and deploys)
#   invoker.json   -> gateway secret GCP_SA_KEY (calls OTP)
set -euo pipefail
: "${PROJECT:?PROJECT=...}"
: "${BILLING:?BILLING=... (gcloud billing accounts list)}"
REGION="${REGION:-southamerica-east1}"

gcloud projects describe "$PROJECT" >/dev/null 2>&1 || gcloud projects create "$PROJECT"
gcloud billing projects link "$PROJECT" --billing-account "$BILLING"
gcloud config set project "$PROJECT"
gcloud services enable run.googleapis.com artifactregistry.googleapis.com \
  billingbudgets.googleapis.com iam.googleapis.com

gcloud artifacts repositories describe otp --location "$REGION" >/dev/null 2>&1 ||
  gcloud artifacts repositories create otp --repository-format docker --location "$REGION"

sa() { gcloud iam service-accounts describe "$1@$PROJECT.iam.gserviceaccount.com" >/dev/null 2>&1 ||
  gcloud iam service-accounts create "$1" --display-name "$2"; }
sa otp-deployer 'GitHub: builds and deploys OTP'
sa otp-invoker 'Cloudflare gateway: calls OTP'
DEPLOYER="otp-deployer@$PROJECT.iam.gserviceaccount.com"
INVOKER="otp-invoker@$PROJECT.iam.gserviceaccount.com"
for role in roles/run.admin roles/artifactregistry.admin roles/iam.serviceAccountUser; do
  gcloud projects add-iam-policy-binding "$PROJECT" --member "serviceAccount:$DEPLOYER" \
    --role "$role" --condition None >/dev/null
done
# The invoker may only call Cloud Run services of this project.
gcloud projects add-iam-policy-binding "$PROJECT" --member "serviceAccount:$INVOKER" \
  --role roles/run.invoker --condition None >/dev/null

mkdir -p keys
gcloud iam service-accounts keys create keys/deployer.json --iam-account "$DEPLOYER"
gcloud iam service-accounts keys create keys/invoker.json --iam-account "$INVOKER"

# Google does not stop at the free tier: an e-mail as soon as anything is billed.
gcloud billing budgets create --billing-account "$BILLING" \
  --display-name "bondiuy-otp: 1 USD" --budget-amount 1USD \
  --filter-projects "projects/$PROJECT" \
  --threshold-rule percent=0.5 --threshold-rule percent=1.0

echo
echo "Done. Next (docs/backend.md):"
echo "  GitHub: variable GCP_PROJECT=$PROJECT, secret GCP_SA_KEY=<keys/deployer.json>,"
echo "          secrets MVD_CLIENT_ID / MVD_CLIENT_SECRET; run the 'otp' workflow."
echo "  Gateway: npx wrangler secret put GCP_SA_KEY < keys/invoker.json"
