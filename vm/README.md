# Virtual machines

Use a separate `feat/vm-<slug>` branch and `vm/<slug>-vm.sh` entry point for each VM. Verify the upstream VM Core API and vendor image checksums. Use the VM lifecycle and test storage, networking, free IDs, failure recovery and updates in isolation before a live test. Keep VM scripts separate from the LXC builder and add a VM-specific test when adding the first VM. The current validation suite runs syntax and ShellCheck on all VM shell scripts.
