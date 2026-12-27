# 0-metallb

MetalLB in L2 (ARP) + BGP mode, providing `LoadBalancer` IPs for workloads (the in-cluster
Traefik ingress VIP `10.255.2.49`). Peers BGP with the UniFi UCG Max.

k3s's built-in ServiceLB (klipper) is disabled in `k3s/inventory.yaml`
(`server_config_yaml: disable: [servicelb]`) so MetalLB owns LoadBalancer
services.

## What this deploys

- MetalLB controller + speaker, with the `frr-k8s` BGP backend (chart default).
- `IPAddressPool/ingress` — pool `10.255.2.40-10.255.2.49` (see `values.yaml` `bgp.ingressPool`).
  `.49` is pinned by Traefik and shared with knot-ssh.
- `BGPPeer/ucg` — neighbor `10.255.0.1`, cluster ASN `64513`, UCG ASN `64512`.
- `BGPAdvertisement/ingress` — advertises the pool over BGP (ECMP across nodes).
- `L2Advertisement/ingress` — answers ARP for pool IPs so same-subnet LAN clients can reach them.

Change IPs/ASNs in `values.yaml` under `bgp:`.

## Apply

```bash
make upgrade
```

## UCG Max BGP configuration (manual, in the UniFi UI)

The UCG side is **not** managed by this repo. UniFi's BGP is FRR-based and
configured by uploading an FRR config file in the UI:
**Settings → Routing → BGP** (upload the `.conf`).

Minimal FRR config to peer with the three cluster nodes. The UCG's local ASN
(`router bgp 64512`) must match `bgp.peer.asn`; each node's ASN must match
`bgp.localAsn` (64513). MetalLB speakers initiate the session from each node.

```frr
router bgp 64512
  bgp router-id 10.255.0.1
  no bgp ebgp-requires-policy

  neighbor k3s peer-group
  neighbor k3s remote-as 64513

  neighbor 10.255.2.51 peer-group k3s
  neighbor 10.255.2.52 peer-group k3s
  neighbor 10.255.2.53 peer-group k3s

  address-family ipv4 unicast
    neighbor k3s activate
    neighbor k3s soft-reconfiguration inbound
  exit-address-family
```

Notes:
- `no bgp ebgp-requires-policy` lets routes be accepted without an explicit
  inbound route-map (fine for a trusted LAN). If the UCG firmware does not
  accept that line, add a permissive `route-map` / prefix-list instead.
- As control-plane/agent membership changes, add/remove `neighbor <nodeIP>`
  lines for every node running a MetalLB speaker.
- The advertised prefix is `10.255.2.49/32`; the UCG installs it with ECMP
  next-hops across the nodes.

## Verify

```bash
# MetalLB pods healthy
kubectl -n metallb-system get pods

# BGP session established (frr-k8s)
kubectl -n metallb-system get frrnodestate -o wide     # per-node BGP state
kubectl -n metallb-system logs ds/metallb-speaker | grep -i bgp

# On the UCG, confirm the neighbors are Established and the /32 is learned.

# End-to-end: a throwaway LoadBalancer service should get an IP from the
# pool other than .49 (which Traefik/knot-ssh hold), i.e. 10.255.2.40-.48.
kubectl create deploy echo --image=ealen/echo-server
kubectl expose deploy echo --type=LoadBalancer --port=80 --target-port=80
kubectl get svc echo -o wide        # EXTERNAL-IP in 10.255.2.40-10.255.2.48
curl http://<echo-external-ip>/     # from a LAN host
kubectl delete svc echo && kubectl delete deploy echo
```

Why both L2 and BGP: clients on the same LAN subnet (`10.255.0.0/22`) as the
pool reach these IPs by ARP, not through the UCG, and BGP mode does not answer
ARP. The `L2Advertisement` serves them: one elected node answers per IP and
another takes over if it fails. Traffic routed through the UCG (other
VLANs/VPN, WAN port forwards) uses the BGP `/32` route, spread across nodes.
