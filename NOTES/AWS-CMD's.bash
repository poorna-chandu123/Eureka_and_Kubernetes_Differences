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


                                                   ########## Phase 7 ##########
												   
												   