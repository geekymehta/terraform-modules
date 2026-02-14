{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DynamoDBStreamsAccess",
      "Effect": "Allow",
      "Action": [
        "dynamodb:GetShardIterator",
        "dynamodb:DescribeStream",
        "dynamodb:GetRecords",
        "dynamodb:ListStreams"
      ],
      "Resource": [
        "arn:aws:dynamodb:${region}:${account_id}:table/appname-message-${environment}/stream/*",
        "arn:aws:dynamodb:${region}:${account_id}:table/appname-conversation-${environment}/stream/*",
        "arn:aws:dynamodb:${region}:${account_id}:table/appname-character-${environment}/stream/*"
      ]
    },
    {
      "Sid": "DynamoDBTableAccess",
      "Effect": "Allow",
      "Action": [
        "dynamodb:BatchGetItem",
        "dynamodb:BatchWriteItem",
        "dynamodb:PutItem",
        "dynamodb:DeleteItem",
        "dynamodb:Scan",
        "dynamodb:Query",
        "dynamodb:UpdateItem",
        "dynamodb:DescribeTable",
        "dynamodb:GetItem",
        "dynamodb:CreateTable",
        "dynamodb:UpdateTable"
      ],
      "Resource": [
        "arn:aws:dynamodb:${region}:${account_id}:table/appname-*-${environment}",
        "arn:aws:dynamodb:${region}:${account_id}:table/appname-*-${environment}/index/*"
      ]
    },
    {
      "Sid": "KCLDynamoDBTables",
      "Effect": "Allow",
      "Action": [
        "dynamodb:CreateTable",
        "dynamodb:DescribeTable",
        "dynamodb:GetItem",
        "dynamodb:PutItem",
        "dynamodb:DeleteItem",
        "dynamodb:UpdateItem",
        "dynamodb:Scan",
        "dynamodb:Query",
        "dynamodb:UpdateTable"
      ],
      "Resource": [
        "arn:aws:dynamodb:${region}:${account_id}:table/appname-*-kinesis-consumer",
        "arn:aws:dynamodb:${region}:${account_id}:table/appname-*-kinesis-consumer/index/*",
        "arn:aws:dynamodb:${region}:${account_id}:table/appname-*-kinesis-consumer-*",
        "arn:aws:dynamodb:${region}:${account_id}:table/appname-*-kinesis-consumer-*/index/*"
      ]
    },
    {
      "Sid": "KinesisAccess",
      "Effect": "Allow",
      "Action": [
        "kinesis:ListShards",
        "kinesis:ListStreamConsumers",
        "kinesis:DescribeStreamConsumer",
        "kinesis:RegisterStreamConsumer",
        "kinesis:SubscribeToShard",
        "kinesis:ListStreams",
        "kinesis:DescribeStreamSummary"
      ],
      "Resource": "arn:aws:kinesis:${region}:${account_id}:stream/*"
    },
    {
      "Sid": "SQSAccess",
      "Effect": "Allow",
      "Action": [
        "sqs:DeleteMessage",
        "sqs:ReceiveMessage",
        "sqs:SendMessage",
        "sqs:GetQueueAttributes"
      ],
      "Resource": "arn:aws:sqs:${region}:${account_id}:appname-waitingqueue-${environment}"
    },
    {
      "Sid": "FirehoseAccess",
      "Effect": "Allow",
      "Action": [
        "firehose:PutRecord",
        "firehose:PutRecordBatch"
      ],
      "Resource": "arn:aws:firehose:${region}:${account_id}:deliverystream/appname-stream-${environment}"
    },
    {
      "Sid": "S3Access",
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:GetObject",
        "s3:PutObjectAcl"
      ],
      "Resource": "arn:aws:s3:::appname-assets-${environment}/*"
    },
    {
      "Sid": "SecretsManagerAccess",
      "Effect": "Allow",
      "Action": "secretsmanager:GetSecretValue",
      "Resource": "arn:aws:secretsmanager:${region}:${account_id}:secret:appname/${environment}*"
    },
    {
      "Sid": "CloudWatchLogsAccess",
      "Effect": "Allow",
      "Action": [
        "logs:TagResource",
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ],
      "Resource": "arn:aws:logs:${region}:${account_id}:log-group:*appname*${environment}*:*"
    },
    {
      "Sid": "ELBAccess",
      "Effect": "Allow",
      "Action": [
        "elasticloadbalancing:RegisterTargets",
        "elasticloadbalancing:DeregisterTargets"
      ],
      "Resource": "arn:aws:elasticloadbalancing:${region}:${account_id}:targetgroup/*"
    },
    {
      "Sid": "SESAccess",
      "Effect": "Allow",
      "Action": "ses:SendEmail",
      "Resource": "*"
    }
  ]
}

