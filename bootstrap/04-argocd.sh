#!/usr/bin/env bash
# 구축 4단계: ArgoCD 설치 + default project 잠금 + platform 루트 앱. 관리자 맥에서 실행 (KUBECONFIG=관리자).
set -euo pipefail
cd "$(dirname "$0")/.."
helm repo add argo https://argoproj.github.io/argo-helm >/dev/null 2>&1 || true
helm upgrade --install argocd argo/argo-cd --version 10.20.6 -n argocd --create-namespace \
  -f platform/argocd/values.yaml --wait --timeout 10m
kubectl apply -f platform/argocd/projects.yaml
kubectl apply -f platform/argocd/root-app.yaml
