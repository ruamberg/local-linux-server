This project aims to transform my old Macbook Pro 13" 2017 (A1708, 8GB RAM + 128GB SSD) into a local server for local application deployments.
This folder should be the main source of truth for this project. Here we will setup all scripts.sh, OpenTofu, mise and all other configurations that will be implemented in the server.
This server should be linux based. It is going to have a function runtime (faasd, scale-to-zero) for serverless-style applications and a Postgres server for application and logs/metrics usage.
This project should take care of setting up CI/CD tools for the server. It should react for deployments from git (GitHub + GitHub Actions).
This project should consider network configuration for security guards, taking in consideration that's a local server. Should be closed and protected. It should also have the possibility to connect to external DNSs if necessary.
