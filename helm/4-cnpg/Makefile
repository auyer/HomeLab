# renovate: datasource=github-releases depName=cloudnative-pg/cloudnative-pg extractVersion=^v(?<version>\d+\.\d+\.\d+)$
CNPG_VERSION=1.31.0
CNPG_BRANCH=release-$(word 1,$(subst ., ,$(CNPG_VERSION))).$(word 2,$(subst ., ,$(CNPG_VERSION)))

apply:
	kubectl apply --server-side -f \
	https://raw.githubusercontent.com/cloudnative-pg/cloudnative-pg/$(CNPG_BRANCH)/releases/cnpg-$(CNPG_VERSION).yaml
