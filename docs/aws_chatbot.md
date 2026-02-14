## AWS Chatbot for Slack Notifications

This Terraform module configures AWS Chatbot to send notifications to a designated Slack channel when alarms are triggered for:
*   ECS cluster (defined in this repository, managed by Terraform).
*   Provisioned DynamoDB tables (defined in the `serverless-backend` repository, managed by Serverless Framework).

### Prerequisites

1.  **AWS Slack Client:** Manually create this via the [AWS Chatbot Console](https://us-east-2.console.aws.amazon.com/chatbot/home?region=us-east-1#/home).
2.  **Slack Channel:** Create a new Slack channel for receiving notifications.

### Configuration Steps

1.  **Retrieve Slack Channel ID:**
  *   Open the Slack channel you created.
  *   Find the Channel ID in the channel's description or details section.

2.  **Retrieve Workspace ID (Team ID):**
  *   Navigate to the AWS Chatbot console.
  *   Locate your configured Slack workspace. The Workspace ID (sometimes referred to as Team ID) will be available there.

3.  **Store Credentials in AWS Secrets Manager:**
    * You need to save both the Workspace ID and Slack Channel ID in AWS Secrets Manager.
    * Use the following commands, replacing `<env_name>` with your environment name (`prod`, `dev`, or `uat`).
    * Replace `workspace_id` and `channel_id` with your actual values:

    ```bash
    # Add AWS_SLACK_BOT_WORKSPACE_ID
    aws secretsmanager put-secret-value \
      --region us-east-1 \
      --secret-id appname/<env_name> \
      --secret-string "$(aws secretsmanager get-secret-value \
        --secret-id appname/<env_name> \
        --query SecretString --output text | \
        sed 's/}$/,"AWS_SLACK_BOT_WORKSPACE_ID":"workspace_id"}/')"
    
    # Add SLACK_BACKEND_INFRA_ALARM_CHANNEL_ID
    aws secretsmanager put-secret-value \
      --region us-east-1 \
      --secret-id appname/<env_name> \
      --secret-string "$(aws secretsmanager get-secret-value \
        --secret-id appname/<env_name> \
        --query SecretString --output text | \
        sed 's/}$/,"SLACK_BACKEND_INFRA_ALARM_CHANNEL_ID":"channel_id"}/')"
    ```

    **Environment Names:**
    * `prod` - Production
    * `dev` - Development
    * `uat` - User Acceptance Testing

4.  **Install Amazon Q Slack App:**
  *   Install the "Amazon Q" app in your Slack organization from the Slack App Directory.

5.  **Add Amazon Q to Slack Channel:**
  *   In the designated Slack channel, invite the Amazon Q bot by typing:
    ```
    /invite @Amazon Q
    ```

6.  **Deploy AWS Chatbot Terraform Module:**
    *   Ensure the `manage_infra.sh` script is executable:
      ```bash
      chmod +x manage_infra.sh
      ```
    *   Run the deployment script (replace `-e dev` with your target environment):
      ```bash
      ./manage_infra.sh -e dev -o deploy -t aws_chatbot -ci
      ```