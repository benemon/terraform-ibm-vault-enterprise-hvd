# Deployment troubleshooting

## Viewing installation logs

During deployment, the output of the `user_data` script can be traced in the following paths.
- `/var/log/cloud-init.log` - Cloud-init execution log.
- `/var/log/cloud-init-output.log` - Standard output from cloud-init.
- `/var/log/vault-cloud-init.log` - Vault-specific installation log.

When a command fails, the log holds the line number and exit code. Find the failing command at that line of the rendered startup script.

## Common issues

### Raft initialization failure

If you see `could not start clustered storage: HeartbeatTimeout is too low`, ensure `vault_raft_performance_multiplier` is set between 1-10 (default is 5).

### Nodes do not join

Nodes join through the load balancers, which serve no traffic for a few minutes after `terraform apply` returns. Until one node has been initialized with `vault operator init`, every join attempt fails and is retried; `failed to get raft challenge` in the Vault log is expected then.

If nodes still do not join after initialization, check the following.
- `vault_fqdn` is a name in the TLS certificate.
- The TLS secret's `intermediate` holds the CA that signed the certificate.

### Volume mount failures

The install script finds its data and audit volumes through the instance metadata service and waits up to a minute for each device. If you see `No volume attachment found` or `did not appear`, check the following.
- The instance metadata service is enabled on the instance. The module's instance templates enable it.
- A custom image presents VPC block storage as `virtio` devices under `/dev/disk/by-id`.

### PKCS #11 seal failures

- `error initializing PKCS#11 library: pkcs11: 0x5: CKR_GENERAL_ERROR` - the library could not write its log. It logs to `pkcs11.log` in `vault_dir_logs`, which must be writable by the Vault user.
- `error logging in to HSM: pkcs11: 0xA0: CKR_PIN_INCORRECT` - the secret named by `sm_vault_seal_pin_crn` is not the PIN of the keystore user.
- A connection error to the keystore - check `vault_seal_pkcs11_endpoint` and that the API key in `sm_vault_seal_api_key_crn` belongs to a service ID with access to the Key Protect Dedicated instance.

### A node is replaced unexpectedly

An instance group deletes a node that fails its load balancer health check for `health_check_interval` x `health_check_retries` seconds. Check that the load balancer security group can reach the Vault instances on `vault_port_api`, and see "Health checks replace nodes" in the README.

## Debug Resources

- [IBM Cloud VPC user data](https://cloud.ibm.com/docs/vpc?topic=vpc-user-data)
- [Cloud-init Debugging Guide](https://cloudinit.readthedocs.io/en/latest/howto/debugging.html#cloud-init-ran-but-didn-t-do-what-it-want-it-to)
