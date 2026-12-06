 AWS DB PSW - C2kNexYfeCJj8mj 
 port 3306 open only to your VPC (172.31.0.0/16)
  
  cd "E:\GIT\Repo-3 for Eureka_and_Kubernetes"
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



												   