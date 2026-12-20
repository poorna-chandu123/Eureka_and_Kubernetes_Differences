 AWS DB PSW - C2kNexYfeCJj8mj 
 port 3306 open only to your VPC (172.31.0.0/16)
  
  cd "E:\GIT\Repo-3 for Eureka_and_Kubernetes\AWS"
                                                 ########## Phase 1  ##########

# it will provide temparory login option to AWS after that only we can do remain work - note : it is temparory in feture after set-up all no need this 
aws login --region ap-southeast-2

                                                   ########## Phase 2 ##########

# instalation CMD's for eksctl and Helm In PowerShell, run these one at a time:
# Helm & eksctl version check 
eksctl version
helm version

# if not instlled then instalation CMD's
# To install Helm (only if missing):
winget install Helm.Helm

# To install eksctl (only if missing):
winget install eksctl

                                                   ########## Phase 3 ########## 

# Next: 1. Create the 6 ECR repositories - Run these in PowerShell with Docker Desktop running:
foreach ($r in "banking-config-server","banking-auth-server","banking-account-service","banking-customer-service","banking-api-gateway","banking-frontend") { aws ecr create-repository --repository-name $r --region ap-southeast-2 }

# 2. Check that they exist

aws ecr describe-repositories --query "repositories[].repositoryName"



                                                   ########## Phase 4 ########## 

# we have to run below CMD's before pushing the images to ECR repo - this required "config.json" changes in C:\Users\poorna chandu\.docker\config.json (Docker's settings file)
aws ecr get-login-password --region ap-southeast-2 | docker login --username AWS --password-stdin 979375015670.dkr.ecr.ap-southeast-2.amazonaws.com												   
#Why this above login is needed

#ECR is a private warehouse, so it doesn't accept images from just anyone. Before Docker can upload (push) an image, AWS must know who you are and that you're allowed to.

# 1. aws ecr get-login-password asks AWS for a temporary visitor pass, a long password that works for about 12 hours.
# 2. docker login hands that pass to Docker and saves it, so every docker push that follows shows the pass automatically.

                                                   ########## Phase 5 ##########

# Next: push the images

# Step 1: tag and push all six images (about 1 GB, so allow several minutes):
$reg="979375015670.dkr.ecr.ap-southeast-2.amazonaws.com"
foreach ($i in "banking-config-server:v2-local","banking-auth-server:v2-fix5","banking-customer-service:v2-fix2","banking-account-service:v2-fix1","banking-api-gateway:v2-fix2","banking-frontend:v2-local") { docker tag $i "$reg/$i"; docker push "$reg/$i" }

# Step 2: verify what is inside ECR:
foreach ($r in "banking-config-server","banking-auth-server","banking-account-service","banking-customer-service","banking-api-gateway","banking-frontend") { Write-Host $r; aws ecr list-images --repository-name $r --query "imageIds[].imageTag" --output text }


                                                   ########## Phase 6 ##########
												   
# NOTE :-  Before this phase 6 CMD's we have to create RDS-DB via AWS console and YML file changes and “cluster-aws.yaml” file as well 

# Precheck's : Check AWS login & naviage path cd "E:\GIT\Repo-3 for Eureka_and_Kubernetes\AWS" (here only our “cluster-aws.yaml” file is avalabile)

# Step 1: check that no cluster exists yet (expected: No clusters found)
eksctl get cluster --region ap-southeast-2

# Step 2: dry run, prints what will be created and builds nothing (check version and nat: gateway: Disable)
eksctl create cluster -f cluster-aws.yaml --dry-run

# Step 3: create the cluster and node (billing starts here, takes about 15 to 20 minutes, do NOT close the window) 
#Note :  config-eks file will create as part of EKS creation, If the file already exists, eksctl will update it with the new cluster configuration  
eksctl create cluster -f cluster-aws.yaml --kubeconfig "$env:USERPROFILE\.kube\config-eks"

# Step 4: if Step 6 stops with ExpiredToken, log in again and check, AWS usually finishes the build on its own
aws login --region ap-southeast-2
eksctl get cluster --region ap-southeast-2
eksctl get nodegroup --cluster banking-eks --region ap-southeast-2
aws cloudformation describe-stacks --region ap-southeast-2 --query "Stacks[*].[StackName,StackStatus]" --output table

# Step 5: save the cluster connection into a separate file (your Docker Desktop setup stays untouched)
aws eks update-kubeconfig --name banking-eks --region ap-southeast-2 --kubeconfig "$env:USERPROFILE\.kube\config-eks"

# Step 6: point THIS window at AWS (repeat in every new window you open for AWS work)
$env:KUBECONFIG="$env:USERPROFILE\.kube\config-eks"

# Step 7: check that kubectl talks to AWS (expected: arn:aws:eks:...:cluster/banking-eks)
kubectl config current-context

# Step 8: check the node (expected: 1 node, STATUS Ready)
kubectl get nodes

# Step 9: check the system pods (expected: aws-node, coredns, kube-proxy all Running)
kubectl get pods -A


### NOTE : Step 7 is only needed if the login expires during Step 6, which happened to you once.

##### End of day: DELETE the cluster so the billing stops
# DELETE the cluster and its node (takes about 10 to 15 minutes)
eksctl delete cluster --region ap-southeast-2 --name banking-eks


                                                   ########## Phase 7 ##########

##Step 1 : pre-checks Before strat Phase 7
												   
# 1. Point this window at the AWS cluster
$env:KUBECONFIG="$env:USERPROFILE\.kube\config-eks"

# 2. Confirm kubectl is talking to AWS (expected: arn:aws:eks:ap-southeast-2:979375015670:cluster/banking-eks)
kubectl config current-context

# 3. Confirm the node is Ready
kubectl get nodes

# 4. Confirm the database is running (expected: available)
aws rds describe-db-instances --db-instance-identifier banking-db --query "DBInstances[0].DBInstanceStatus" --output text												   
## Step 2: create the namespace
# 1. Go to your AWS Kubernetes files
cd "E:\GIT\Repo-3 for Eureka_and_Kubernetes\AWS\kubernetes-setup-AWS"

# 2. Check that the files are here (you should see namespace-v2.yaml and the config-server files)
dir

# 3. Create the namespace (expected: namespace/banking-v2 created)
kubectl apply -f namespace-v2.yaml

# 4. Check that it exists
kubectl get namespaces


## Step 3: create the database password Secret

# 1. Create the Secret (expected: secret/banking-db-secret created)
kubectl create secret generic banking-db-secret -n banking-v2 --from-literal=password='C2kNexYfeCJj8mj'

# 2. Check that it exists (expected: TYPE Opaque, DATA 1). This does not show the password.
kubectl get secret banking-db-secret -n banking-v2

### Note :  if we create Wrong PSW below is the DELETE CMD after this we have to run create CMD above 
kubectl delete secret banking-db-secret -n banking-v2

                                            ## config server alone start ###
## Step 4: start the config server

# 1. Start it (expected: deployment.apps/config-server-v2 created, service/config-server-v2 created)
kubectl apply -f config-server-deployment-v2.yaml -f config-server-service-v2.yaml

# 2. Watch the pod start (wait until STATUS is Running and READY is 1/1, then press Ctrl+C)
kubectl get pods -n banking-v2 -w

# 3. Read the startup log (look for "Started ConfigServerApplication" and no Git errors)
kubectl logs -n banking-v2 -l app=config-server-v2 --tail=50

# 4. The key test: ask the config server for auth-server's settings, from inside the cluster
kubectl run curltest -n banking-v2 --rm -i --restart=Never --image=curlimages/curl -- curl -s http://config-server-v2:8888/auth-server/v2


                                                 ## Strating 3 data base services next ##

## Step 5: start the three database services
 
# 1. Stay in the AWS Kubernetes folder
cd "E:\GIT\Repo-3 for Eureka_and_Kubernetes\AWS\kubernetes-setup-AWS"

# 2. Check that each service points to its OWN schema (expected: auth_service_db, customer_service_db, account_service_db, one each)
Select-String -Path auth-server-deployment-v2.yaml,customer-service-deployment-v2.yaml,account-service-deployment-v2.yaml -Pattern "_db\?" | ForEach-Object { $_.Filename + "  " + ($_.Line -replace '.*(\w+_service_db).*','$1') }

# 3. Check that the database is running (expected: available; if it says backing-up, wait a few minutes and run it again)
aws rds describe-db-instances --db-instance-identifier banking-db --query "DBInstances[0].DBInstanceStatus" --output text

# 4. Start the three services (6 files in one command)
kubectl apply -f auth-server-deployment-v2.yaml -f auth-server-service-v2.yaml -f customer-service-deployment-v2.yaml -f customer-service-service-v2.yaml -f account-service-deployment-v2.yaml -f account-service-service-v2.yaml

# 5. Watch the pods (wait for all three to show 1/1 Running, then press Ctrl+C). Expect 1 to 3 minutes.
kubectl get pods -n banking-v2 -w


## NOTE : If a pod doesn't reach 1/1, run the matching command (send me its output):

kubectl logs -n banking-v2 -l app=auth-server-v2 --tail=60
kubectl logs -n banking-v2 -l app=customer-service-v2 --tail=60
kubectl logs -n banking-v2 -l app=account-service-v2 --tail=60


## Step 5b: confirm the database part worked - just Check CMD's

# 1. Auth service log (look for: HikariPool ... Start completed, create table, Started ...Application; no "Access denied" or ERROR)
kubectl logs -n banking-v2 -l app=auth-server-v2 --tail=400 | Select-String -Pattern "HikariPool|create table|Access denied|ERROR|Started"

# 2. Customer service log
kubectl logs -n banking-v2 -l app=customer-service-v2 --tail=400 | Select-String -Pattern "HikariPool|create table|Access denied|ERROR|Started"

# 3. Account service log
kubectl logs -n banking-v2 -l app=account-service-v2 --tail=400 | Select-String -Pattern "HikariPool|create table|Access denied|ERROR|Started"

# 4. Restart counters (expected: RESTARTS 0 for all)
kubectl get pods -n banking-v2

# 5. How much of the node's memory and CPU is already reserved (needed before we add the gateway and frontend)
kubectl describe nodes | Select-String -Pattern "Allocated resources" -Context 0,8


## Step 5c (optional, 1 minute): see the schemas yourself
kubectl run mysqlclient -n banking-v2 --rm -i --restart=Never --image=mysql:8.4 -- mysql -h banking-db.czok0m4e4apn.ap-southeast-2.rds.amazonaws.com -u admin -p'C2kNexYfeCJj8mj' -e "SHOW DATABASES; SELECT table_schema, table_name FROM information_schema.tables WHERE table_schema LIKE '%_service_db';"

## Step 6 (the gateway and the frontend)

# 1. Stay in the AWS Kubernetes folder
cd "E:\GIT\Repo-3 for Eureka_and_Kubernetes\AWS\kubernetes-setup-AWS"

# 2. Start the gateway and the frontend (4 files in one command)
kubectl apply -f api-gateway-deployment-v2.yaml -f api-gateway-service-v2.yaml -f frontend-deployment-v2.yaml -f frontend-service-v2.yaml

# 3. Watch the pods (wait for both new pods to show 1/1 Running, then Ctrl+C). The frontend may take a few minutes.
kubectl get pods -n banking-v2 -w

# 4. (Optional) real memory use. If it says "Metrics API not available", just skip it.
kubectl top nodes


## After ALL services running we have run below CMD's in 2nd PowerShell tab and need to open Application in browser "http://localhost:4200/"

# 1. Point this window at AWS
$env:KUBECONFIG="$env:USERPROFILE\.kube\config-eks"

# 2. Confirm (expected: arn:aws:eks:ap-southeast-2:979375015670:cluster/banking-eks)
kubectl config current-context

# 3. Open the tunnel to the frontend (leave this window open)
kubectl port-forward -n banking-v2 svc/frontend-v2 4200:4200


## NOTE  

## if any YML File changed for any specific service we have to follw below CMD's

# Go to the folder
cd "E:\GIT\Repo-3 for Eureka_and_Kubernetes\AWS\kubernetes-setup-AWS"

# Apply the change; Kubernetes starts a new config-server pod
kubectl apply -f config-server-deployment-v2.yaml

# Wait until the new pod is ready (expected: successfully rolled out)
kubectl rollout status deployment/config-server-v2 -n banking-v2

# Ask the config server for auth-server's settings again
kubectl run curltest -n banking-v2 --rm -i --restart=Never --image=curlimages/curl -- curl -s http://config-server-v2:8888/auth-server/v2




## to save credit we have to DELETE the EC2 

#Step 1: stop anything using the cluster.
# Close any window running kubectl port-forward (press Ctrl+C there).
# If you started the Workbench helper pod earlier, delete it (an error "not found" is fine):
kubectl delete pod db-proxy -n banking-v2

#Step 2: delete your app namespace. Your app only has internal services, so it's quick and just keeps things tidy:
kubectl delete namespace banking-v2

#Step 3: log in fresh. Deleting takes 10 to 15 minutes, and last time the login expired in the middle:
aws login --region ap-southeast-2

# Step 4: delete the cluster and the node. --wait makes eksctl wait until everything is really gone:
eksctl delete cluster --region ap-southeast-2 --name banking-eks --wait

                                     
									 ## Confirm that it's really gone ##
									 
# 1. Clusters (expected: No clusters found)
eksctl get cluster --region ap-southeast-2

# 2. CloudFormation stacks (expected: an empty table, no eksctl-banking-eks-* rows)
aws cloudformation describe-stacks --region ap-southeast-2 --query "Stacks[*].[StackName,StackStatus]" --output table

# 3. Running EC2 computers (expected: an empty result)
aws ec2 describe-instances --region ap-southeast-2 --filters Name=instance-state-name,Values=running --query "Reservations[*].Instances[*].[InstanceId,InstanceType]" --output table

# 4. Load balancers (expected: an empty result)
aws elbv2 describe-load-balancers --region ap-southeast-2 --query "LoadBalancers[*].[LoadBalancerName,State.Code]" --output table

# 5. NAT gateways (expected: an empty result, we never created one)
aws ec2 describe-nat-gateways --region ap-southeast-2 --filter Name=state,Values=available --query "NatGateways[*].NatGatewayId" --output table

# 6. Loose disks (expected: an empty result)
aws ec2 describe-volumes --region ap-southeast-2 --query "Volumes[*].[VolumeId,State,Size]" --output table

# 7. Elastic IPs (expected: an empty result)
aws ec2 describe-addresses --region ap-southeast-2 --query "Addresses[*].PublicIp" --output table									 


 ### After Ec2 DELETE , STOP DB as well