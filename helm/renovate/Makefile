SHELL := /bin/bash
NAMESPACE ?= renovate
RELEASE ?= renovate

upgrade:
	helm upgrade --install -n $(NAMESPACE) $(RELEASE) . --create-namespace

uninstall:
	helm uninstall -n $(NAMESPACE) $(RELEASE)

lint:
	helm lint .
	helm template . >/dev/null

# Trigger a one-off run of the github target now (outside the schedule).
run-now:
	kubectl create job -n $(NAMESPACE) \
		--from=cronjob/renovate-github renovate-manual-$$(date +%s)

logs:
	kubectl logs -n $(NAMESPACE) -l renovate.target=github --tail=200 -f

# Seal a personal access token into templates/sealed-renovate-$(TARGET).yaml as
# the secret "renovate-$(TARGET)" (key RENOVATE_TOKEN). Defaults to the github
# target; for a mirror run e.g. `make secrets/create TARGET=forgejo`.
# Follows the kubeseal pattern used by the other charts (e.g. futo-notes).
TARGET ?= github
secrets/create:
	@echo "Enter the $(TARGET) personal access token:" && read -s PAT && echo && \
	kubectl create secret generic renovate-$(TARGET) \
		-n $(NAMESPACE) \
		--from-literal=RENOVATE_TOKEN="$$PAT" \
		--dry-run=client -o yaml | \
	kubeseal --format yaml -o yaml > templates/sealed-renovate-$(TARGET).yaml && \
	echo "Created templates/sealed-renovate-$(TARGET).yaml"
