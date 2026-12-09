---
id: xb-08
title: Headless and ClusterIP Services with a named port
domain: networking
competency: net-services
host: cp1
minutes: 6
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Service
    url: https://kubernetes.io/docs/concepts/services-networking/service/
  - label: DNS for Services and Pods
    url: https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/
  - label: StatefulSets
    url: https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/
---

## Task

StatefulSet `web` in namespace `xb-08` runs two Pods (`web-0`, `web-1`) labelled `app=web`. Their container exposes a port named `http`. The StatefulSet expects a governing Service called `web-headless`, which does not exist yet.

1. Create the headless Service `web-headless` for the Pods labelled `app=web`: one port named `http`, port `80`, with the target port given by its name `http` (not by number).
2. Create a second Service `web` of type ClusterIP for the same Pods: one port named `http`, port `8080`, target port again by the name `http`.
3. Write the fully qualified DNS name under which Pod `web-1` alone can be reached to `/opt/cka/xb-08/pod-dns.txt`.

## Hints

### Hint

A headless Service is a normal Service with `clusterIP: None`. It gets no virtual IP; its DNS name returns the Pod addresses directly. `kubectl create service clusterip <name> --clusterip=None --tcp=80:http --dry-run=client -o yaml` gives a starting point, but check the generated `selector` and port `name`: both need editing.

### Hint

`targetPort` accepts a number or the name of a container port. With `targetPort: http` the Service follows whatever number the container declares under that name.

### Hint

Pods of a StatefulSet get their own DNS record through the governing headless Service: `<pod-name>.<service-name>.<namespace>.svc.cluster.local`. Test it from a temporary Pod: `kubectl -n xb-08 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- http://web-1.web-headless`.

## Checks

- Service web-headless is headless, selects app=web and maps port http 80 to the named target port http
- Pod web-0 answers under its own DNS name web-0.web-headless
- Service web is a ClusterIP Service that selects app=web and maps port http 8080 to the named target port http
- Service web answers on port 8080 from inside the cluster
- File pod-dns.txt holds the DNS name of Pod web-1

## Solution

```bash
cat <<'EOF' | k apply -f -
apiVersion: v1
kind: Service
metadata:
  name: web-headless
  namespace: xb-08
spec:
  clusterIP: None
  selector:
    app: web
  ports:
    - name: http
      port: 80
      targetPort: http
---
apiVersion: v1
kind: Service
metadata:
  name: web
  namespace: xb-08
spec:
  type: ClusterIP
  selector:
    app: web
  ports:
    - name: http
      port: 8080
      targetPort: http
EOF

k -n xb-08 get svc,endpointslices
echo web-1.web-headless.xb-08.svc.cluster.local > /opt/cka/xb-08/pod-dns.txt

k -n xb-08 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://web-1.web-headless.xb-08.svc.cluster.local
k -n xb-08 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://web:8080
```

Why it works: a Service finds its Pods through the label selector and forwards its `port` to the Pods' `targetPort`. Writing the target as the name `http` makes the Service look up the container port with that name in each Pod, so the Service keeps working if the number changes. `clusterIP: None` makes the Service headless: there is no virtual IP and no load balancing, and DNS answers with the Pod addresses. Because the StatefulSet names `web-headless` as its `serviceName`, every Pod also gets a stable record of its own, `<pod>.<service>.<namespace>.svc.cluster.local`. The second Service is an ordinary ClusterIP Service: one stable address on port 8080 that spreads requests over both Pods.
