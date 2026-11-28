FROM bitnami/kubectl:latest

USER root

RUN install_packages tzdata \
    && ln -sf /usr/share/zoneinfo/Asia/Seoul /etc/localtime \
    && echo "Asia/Seoul" > /etc/timezone

# Install required tools
RUN install_packages bash curl jq coreutils

# Add script
COPY pvc_monitor.sh /scripts/pvc_monitor.sh
RUN chmod +x /scripts/pvc_monitor.sh

WORKDIR /scripts

ENTRYPOINT ["/bin/bash"]

