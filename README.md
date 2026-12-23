# Assignment 9 - DevOps Auto Scaling

## Overview

## part A

# Post-mortem of Eid night:
Bazarbd system collapse becouse of spof . This system have one point it handle suppose 1000 user but when the user request 10000 the system cannot handle this request.the single server cpu and memory used increased rapidly that,s why it collapse.this single server cannot handle new process thats why it collapse and e-commerce-site get slow and user request timeout and server al last down.if auto scaling i adjust 12:07 existing ec2 user cpu increase 12:08 cloudwatch monitoring and if cpu target up 60 % new scaling policy out then 12:09 Asg uses launch template to create new ec2 instance then 12:10 new ec2 boot start application start then tg check health and 12:11 if ec2 healthy the load balancer distribute traffic new instance 

# "Why not just keep extra servers running all year?"
keeping running instance all year that is not necessary because of as a example i have 100 user i maintain this user in a single instance but when our sales increase for offer that time user growth rapidly and specificcaly that time my user maybe 1000 and i need another instance so i that time should be my instance increase . For this system i save my cost because of when my sale increase my instance cost is maintainable . i pay for this but when i user multiple instance not use asg my sell down but my aws cost ready to pay that is costly. so Auto Scaling is a better solution for both cost and availability.

## AMI vs Launch Template

The analogy of an AMI as a recipe book and a Launch Template as a kitchen order slip is mostly correct. An AMI contains the operating system, installed software, and application configuration needed to create an EC2 instance. A Launch Template defines how to launch that instance using the AMI. It includes additional settings such as instance type, security groups, key pair, IAM instance profile, storage configuration, and user data. An AMI provides the server's software environment, while a Launch Template provides the launch instructions. Both work together to help an Auto Scaling Group launch consistent EC2 instances automatically.


# Two doctors, one patient — Health Checks: 
An EC2 health check monitors the underlying instance and its system status, while an ELB health check checks whether the application is responding correctly to requests. For example, an EC2 instance may be running normally, but its Node.js application might have crashed. In this situation, the EC2 health check may still report the instance as healthy, even though users cannot access the application. However, the ELB health check can detect the problem by sending a request to the application's health endpoint and receiving no valid response. The ELB health check would save us by marking the instance unhealthy and stopping new traffic from being sent to it. If configured in the Auto Scaling Group, it can also trigger instance replacement.

### What is Self-Healing?

Self-Healing is an automated process where a system detects failures and recovers without human intervention. If one of BazarBD's backend EC2 instances suddenly terminates, the Target Group detects that the instance is unhealthy or unavailable. The Load Balancer stops sending new traffic to that instance and continues routing requests to the remaining healthy instances. Meanwhile, the Auto Scaling Group detects that the number of running instances is below the desired capacity. It uses the Launch Template to launch a replacement EC2 instance from the configured AMI. After the new instance passes its health checks, the Target Group marks it healthy, and the Load Balancer starts sending traffic to it. This process restores the desired capacity automatically and is known as Self-Healing.


### Part B

## Pick the right Scaling Policy: 
Situation	Recommended Scaling Policy	Reason
(a) Traffic rises and falls gradually throughout the day.	Target Tracking	Target Tracking automatically adjusts the number of EC2 instances to maintain a predefined metric target, such as 50% average CPU utilization. It scales out when demand increases and scales in when demand decreases.
(b) A flash sale suddenly makes traffic jump 10x.	Step Scaling	Step Scaling uses CloudWatch alarms and predefined thresholds to determine how many EC2 instances to add or remove. For example, if CPU utilization exceeds 85%, it can add four EC2 instances.
(c) A live offer starts every Friday at 9 PM.	Scheduled Scaling	Since the event happens at a predictable time, we can increase the desired capacity before 9 PM, ensuring additional EC2 instances are ready before traffic increases. After the offer ends, we can reduce the capacity.

# The Min, Max, Desired puzzle: 
The Min, Max, Desired Puzzle
Setting the Auto Scaling Group (ASG) maximum capacity to 100 without proper planning can create several risks:Cost Explosion: If traffic suddenly increases, ASG may launch many EC2 instances, resulting in unexpectedly high AWS bills.Database Connection Exhaustion: Each EC2 instance may create multiple database connections. For example, if 100 instances each use 20 connections, the database may receive up to 2,000 connections. This could exceed its connection limit and cause application failures.AWS Service Limits: AWS accounts have service quotas, such as EC2 vCPU limits. Even if the ASG Max is 100, AWS may not have enough available quota to launch all instances.Downstream Bottlenecks: Increasing EC2 instances does not guarantee that the database, Redis, or external APIs can handle the additional workload. These dependencies may become overloaded.


### The Cooldown Story

**1. What is this behavior called?**

This behavior is called **Scaling Oscillation**, also known as **Flapping**. It happens when an Auto Scaling Group repeatedly scales out and scales in within a short period.

**2. Why did it happen?**

The engineer configured the cooldown and warmup periods to zero. As a result, Auto Scaling could make new scaling decisions without allowing enough time for newly launched instances to become fully operational.

For example, when CPU utilization increases, Auto Scaling launches new EC2 instances. Once capacity increases, CPU utilization may drop temporarily, causing instances to be terminated. After scaling in, CPU utilization may rise again, triggering another scale-out operation. This creates a continuous scaling cycle.

**3. How would you fix it?**

- Configure an appropriate instance warmup period based on the application's actual startup and readiness time.
- Use suitable cooldown periods when using Simple Scaling policies.
- Configure scale-in behavior carefully to avoid terminating instances too quickly.
- Prefer Target Tracking for workloads where maintaining a target metric is appropriate.
- Monitor CloudWatch metrics such as CPU utilization and ALB request count to identify unstable scaling behavior.


### The CI/CD Headache

**1. Will the new instance run old code or new code?**

It depends on the Launch Template and deployment configuration. If the AMI contains the old application code, the new EC2 instance may start with the old code (v1), even though the deployment of new code (v2) is already in progress.

**2. What is the problem?**

This can cause different application versions to run simultaneously across the Auto Scaling Group, resulting in inconsistent behavior, unexpected bugs, and deployment issues.

**3. How does AWS CodeDeploy solve it?**

AWS CodeDeploy integrates with Auto Scaling Groups through Deployment Groups. It manages application deployments across existing instances and can include newly launched instances in the deployment process, helping them receive the intended application revision.

### Blue/Green Deployment — A Tale of Two Shops

1. BazarBD had two identical shops: Blue Shop and Green Shop.
2. Blue Shop was serving all customers with the old application version (v1).
3. The development team wanted to release a new version (v2).
4. Instead of updating Blue Shop directly, they deployed v2 to Green Shop.
5. They tested Green Shop carefully to ensure everything worked correctly.
6. After successful testing, they switched customer traffic from Blue Shop to Green Shop.
7. Now, Green Shop was serving customers with the new version.
8. Suddenly, customers started experiencing payment errors in Green Shop.
9. The team immediately switched traffic back to Blue Shop, restoring the old working version.
10. This process of returning to the previous version is called **Rollback**.

**This is Blue/Green Deployment:** Two identical environments allow safer deployments, quick traffic switching, and easy rollback.


### Comparison of In-Place, Rolling, and Blue/Green Deployments

| Criteria | In-Place Deployment | Rolling Deployment | Blue/Green Deployment |
|---|---|---|---|
| Advantages | Simple and inexpensive to implement. | Updates instances gradually and reduces downtime. | Safer deployment with quick traffic switching and rollback. |
| Disadvantages | May cause downtime during deployment. | Old and new versions may run simultaneously. | Requires two separate environments, increasing infrastructure costs. |
| Cost | Low | Medium | High |
| Rollback Speed | Slow | Medium | Fast |

### My Choice for BazarBD's Eid Sale

I would choose **Blue/Green Deployment** for releasing a new version before BazarBD's Eid sale.

Eid is a high-traffic period, so application availability and customer experience are extremely important. Blue/Green deployment allows us to deploy and test the new version in the Green environment while the Blue environment continues serving customers.

After successful testing, we can switch production traffic to Green. If any critical issue occurs, we can quickly redirect traffic back to Blue.

Although Blue/Green deployment costs more because it requires two environments, its lower deployment risk and faster rollback make it the best choice for this critical business event.

**Conclusion:** For BazarBD's Eid sale, I would prioritize reliability and fast recovery over infrastructure cost, making Blue/Green deployment the preferred strategy.


### Creative Challenge: Infrastructure as Code vs Manual AWS Console

I strongly agree with the statement: **"Managing Auto Scaling without Infrastructure as Code is like keeping accounts in a handwritten ledger."**

Creating an Auto Scaling Group manually through the AWS Console may be easy for beginners or small experiments. However, managing production infrastructure manually becomes difficult as the system grows.

The real-world differences are:

| Criteria | AWS Console | Terraform |
|---|---|---|
| Infrastructure Creation | Manual configuration | Code-based configuration |
| Repeatability | Requires repeating manual steps | Reuses the same configuration |
| Version Control | No built-in configuration versioning | Git tracks infrastructure changes |
| Consistency | Human errors can cause differences | Helps maintain consistent environments |
| Change Review | Manual inspection | `terraform plan` shows proposed changes |
| Automation | Limited manual workflow | Integrates with CI/CD pipelines |
| Team Collaboration | Difficult to standardize | Supports code reviews and collaboration |

**Real-World Example:**

Suppose BazarBD has a production Auto Scaling Group with a minimum capacity of 2, desired capacity of 2, and maximum capacity of 10.

If it is created manually through the Console, recreating the same infrastructure in another environment requires repeating the configuration steps. This increases the risk of human error.

With Terraform, the ASG configuration is written in `.tf` files and stored in Git. The same code can be reused to create consistent infrastructure across development, staging, and production environments.

Terraform also provides planning, state management, and automation capabilities, making infrastructure changes more controlled and predictable.

**Conclusion:**

AWS Console is useful for learning, troubleshooting, and quick experiments. However, for production systems like BazarBD, I would prefer Terraform because it provides repeatability, version control, consistency, collaboration, and automation.

Infrastructure should be managed like application code rather than relying entirely on manual configuration.



## Part C: Hands-on Tasks — Auto Scaling

### 1. AMI
![AMI](screenshots/part-c-ami.png)

### 2. Launch Template
![Launch Template](screenshots/part-c-lt.png)

### 3. Auto Scaling Group (ASG)
![ASG](screenshots/part-c-asg.png)

### 4. Self-Healing
![Self Healing](screenshots/part-c-self-healing.png)

### 5. Application Verification
![Application](screenshots/part-c-application.png)






## Part D: CI/CD Pipeline and Auto Scaling


### 1. Application Load Balancer (ALB)
![Backend ALB](/screenshots/part-d-alb.png)

### 2. Target Group
![Target Group](/screenshots/part-d-tg.png)

### 3. Backend Auto Scaling Group
![Backend ASG](/screenshots/part-d-asg.png)

### 4. AWS CodeBuild
![CodeBuild](/screenshots/part-d-codebuild.png)

### 5. S3 Artifact Bucket
![S3 Artifact Bucket](/screenshots/part-d-s3.png)

### 6. AWS CodeDeploy
![CodeDeploy](/screenshots/part-d-codedeploy.png)

### 7. CodeDeploy Deployment Details
![CodeDeploy Deployment Details](/screenshots/part-d-codedeploy-1.png)

### 8. Zero-Downtime Deployment Verification
![Zero Downtime Deployment](/screenshots/part-d-zero-downtime.png)

### 9. New EC2 Instance Receives Latest Application Code
![New EC2 Instance](/screenshots/part-d-new-ec2.png)