#!/bin/bash
echo "ECS_CLUSTER=${aws_ecs_cluster_name}" >> /etc/ecs/ecs.config

#Install Cloudwatch agent
sudo yum -y install amazon-cloudwatch-agent

#Set the configuration file:
echo '{"logs": {"metrics_collected": {"emf": { }}}}' | sudo tee -a /opt/aws/amazon-cloudwatch-agent/bin/config.json > /dev/null

#setup the service
sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a fetch-config -m ec2 -c file:/opt/aws/amazon-cloudwatch-agent/bin/config.json -s