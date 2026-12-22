# Secure image pipeline

[![Pipeline](https://github.com/zuzu-18/secure-image-pipeline/actions/workflows/pipeline.yml/badge.svg)](https://github.com/zuzu-18/secure-image-pipeline/actions/workflows/pipeline.yml)

Signing an image does nothing until something refuses the unsigned ones. This pipeline scans and signs a container image, then starts a Kubernetes cluster and tries to get past the check.

## What happens on every push

1. **Build** a small Go service into an image with no shell and no root user.
2. **Scan** it with Trivy. A serious weakness that has a fix, or a leaked secret, stops the release. The same step scans an old nginx image and fails if that one gets through.
3. **Sign** it with Cosign, using the workflow's own GitHub identity. There is no signing key to store or leak.
4. **Attach** a signed list of everything inside the image (an SBOM).
5. **Enforce** it: Kyverno, in a new `kind` cluster, only lets images signed by this workflow on `main` into the `prod` namespace.

## Result on 23 December 2026

| Image | Expected | Result |
|---|---|---|
| Signed by the pipeline | allowed | allowed |
| Same repository, not signed | refused | refused |
| Public nginx image | refused | refused |
| Unsigned image hidden as an init container | refused | refused |

A refusal only counts when the policy's own message comes back, so a network error can't pass as a success. The pods are sent as server-side dry runs: the cluster makes the real decision, but nothing starts.

## Use the policy in your cluster

You need Kyverno 1.20. In [policy/signed-images.yaml](policy/signed-images.yaml), change:

- `subject` to your own workflow and branch
- `kubernetes.io/metadata.name` to the namespace you want to protect
- `credentials`, which names a registry secret called `ghcr` in the `kyverno` namespace. Remove it if your images are public.

Then run `kubectl apply -f policy/`, and try an unsigned image before you rely on it.

## Limits

- Only the `prod` namespace is protected.
- Every image in `prod` must be signed by this one workflow. Sidecars from other vendors need their own rule.
- Init and debug containers are banned instead of checked, which is strict and simple.
- `failurePolicy: Fail` means no new pods in `prod` while Kyverno is down. Run more than one replica of it in production.
- The SBOM is signed and stored, but the policy doesn't require it.
