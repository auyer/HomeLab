# MetalLB's CR webhooks (failurePolicy: Fail) must be running before the
# IPAddressPool/BGPPeer/BGPAdvertisement CRs are applied, so this is two-phase:
#   1. install the chart and wait for the controller/webhook to be Ready
#   2. render the CR templates and apply them
upgrade:
	helm dependency build
	helm upgrade --install metallb . --namespace metallb-system --create-namespace --wait
	kubectl -n metallb-system rollout status deploy/metallb-controller --timeout=120s
	helm template metallb . --namespace metallb-system --show-only templates/bgp.yaml --set bgp.enabled=true | kubectl apply -f -
