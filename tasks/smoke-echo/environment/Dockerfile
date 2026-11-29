# 本机 docker hub 直连被墙（auth.docker.io RST）：
# 基础镜像走 daocloud 镜像源，apt 走 aliyun；TB 真实任务需要 daemon 级 mirror/代理（待拍板）
FROM docker.m.daocloud.io/library/ubuntu:24.04

RUN sed -i 's|http://archive.ubuntu.com|http://mirrors.aliyun.com|g; s|http://security.ubuntu.com|http://mirrors.aliyun.com|g' /etc/apt/sources.list.d/ubuntu.sources \
    && apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /root

CMD ["sleep", "infinity"]
