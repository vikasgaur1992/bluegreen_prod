// Jenkinsfile - Provision with Terraform + rolling patch across two sets
//
// Set1 (AZ 1a): web1 + app1        Set2 (AZ 1b): web2 + app2
//
// ACTION
//   PLAN                 terraform plan only
//   PROVISION            terraform plan + apply (VPC, 4 EC2, 2 ALBs)
//   PATCH                patch existing servers (IDs read from Terraform state)
//   PROVISION_AND_PATCH  apply, wait for SSM, then patch
//   DESTROY              terraform destroy (typed confirmation required)
//
// Patch flow for a set (e.g. SET1):
//   verify SET2 healthy -> drain SET1 from web+app target groups (traffic -> SET2)
//   -> patch SET1 via SSM + reboot -> re-register SET1 -> verify healthy
//   TARGET_SET=BOTH patches SET1 first, then SET2 (never both at once).

pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()          // one run at a time: protects TF state + traffic shifting
        timeout(time: 4, unit: 'HOURS')
    }

    parameters {
        choice(name: 'ACTION',
               choices: ['PLAN', 'PROVISION', 'PATCH', 'PROVISION_AND_PATCH', 'DESTROY'],
               description: 'What to run')
        choice(name: 'ENVIRONMENT', choices: ['dev', 'prod'],
               description: 'Selects terraform/envs/<env>.tfvars and the state key')
        choice(name: 'TARGET_SET', choices: ['SET1', 'SET2', 'BOTH'],
               description: 'Patch target (BOTH = SET1 then SET2)')
        choice(name: 'PATCH_OPERATION', choices: ['Install', 'Scan'],
               description: 'Install = apply patches, Scan = report only')
        booleanParam(name: 'MANUAL_APPROVAL', defaultValue: true,
                     description: 'Ask for approval before apply and before draining a set')
        booleanParam(name: 'DRY_RUN', defaultValue: false,
                     description: 'Patch stages only: print AWS CLI actions without running them')
    }

    environment {
        PATH = "/opt/homebrew/bin:/usr/local/bin:${env.PATH}"
        AWS_REGION         = 'us-east-1'            // <-- EDIT
        AWS_DEFAULT_REGION = "${AWS_REGION}"
        PROJECT            = 'webapp'               // <-- EDIT

        // Remote state (create once, see README notes) <-- EDIT
        TF_STATE_BUCKET    = 'tcp-command-center-terraform-state-474727059017'
        TF_LOCK_TABLE      = 'tcp-command-center-terraform-locks'

        TF_IN_AUTOMATION   = '1'
        TF_INPUT           = '0'
    }

    stages {

        stage('Checkout') {
            steps { checkout scm }
        }

        stage('Terraform init & validate') {
            steps {
                dir('terraform') {
                    sh '''
                        terraform version
                        aws sts get-caller-identity
                        terraform fmt -check -recursive || echo "WARN: terraform fmt differences found"
                        terraform init -reconfigure \
                          -backend-config="bucket=${TF_STATE_BUCKET}" \
                          -backend-config="key=${PROJECT}/${ENVIRONMENT}/terraform.tfstate" \
                          -backend-config="region=${AWS_REGION}" \
                          -backend-config="dynamodb_table=${TF_LOCK_TABLE}" \
                          -backend-config="encrypt=true"
                        terraform validate
                    '''
                }
            }
        }

        stage('Terraform plan') {
            when { expression { params.ACTION in ['PLAN', 'PROVISION', 'PROVISION_AND_PATCH', 'DESTROY'] } }
            steps {
                dir('terraform') {
                    script {
                        def destroyFlag = (params.ACTION == 'DESTROY') ? '-destroy' : ''
                        sh """
                            terraform plan -no-color ${destroyFlag} ${tfVarArgs()} -out=tfplan
                            terraform show -no-color tfplan > tfplan.txt
                        """
                    }
                }
                archiveArtifacts artifacts: 'terraform/tfplan.txt', allowEmptyArchive: true
            }
        }

        stage('Approve apply') {
            when {
                allOf {
                    expression { params.ACTION in ['PROVISION', 'PROVISION_AND_PATCH'] }
                    expression { params.MANUAL_APPROVAL || params.ENVIRONMENT == 'prod' }
                }
            }
            steps {
                input message: "Review tfplan.txt (build artifacts). Apply to '${params.ENVIRONMENT}'?",
                      ok: 'Apply'
            }
        }

        stage('Terraform apply') {
            when { expression { params.ACTION in ['PROVISION', 'PROVISION_AND_PATCH'] } }
            steps {
                dir('terraform') {
                    sh 'terraform apply -input=false -no-color tfplan'
                }
                script {
                    echo "Web URL: http://${tfOut('web_alb_dns_name')}"
                }
            }
        }

        stage('Terraform destroy') {
            when { expression { params.ACTION == 'DESTROY' } }
            steps {
                script {
                    def answer = input(
                        message: "DESTROY everything in '${params.ENVIRONMENT}'? Review tfplan.txt first.",
                        parameters: [string(name: 'CONFIRM', defaultValue: '',
                                            description: "Type '${params.ENVIRONMENT}' to confirm")]
                    )
                    if (answer != params.ENVIRONMENT) {
                        error('Destroy not confirmed.')
                    }
                }
                dir('terraform') {
                    sh 'terraform apply -input=false -no-color tfplan'   // plan was created with -destroy
                }
            }
        }

        stage('Load Terraform outputs') {
            when { expression { params.ACTION in ['PATCH', 'PROVISION_AND_PATCH'] } }
            steps {
                script {
                    env.SET1_WEB   = tfOut('set1_web_id')
                    env.SET1_APP   = tfOut('set1_app_id')
                    env.SET2_WEB   = tfOut('set2_web_id')
                    env.SET2_APP   = tfOut('set2_app_id')
                    env.WEB_TG_ARN = tfOut('web_tg_arn')
                    env.APP_TG_ARN = tfOut('app_tg_arn')
                    env.WEB_PORT   = tfOut('web_port')
                    env.APP_PORT   = tfOut('app_port')
                    echo "Set1: web=${env.SET1_WEB} app=${env.SET1_APP}"
                    echo "Set2: web=${env.SET2_WEB} app=${env.SET2_APP}"
                }
            }
        }

        stage('Wait for SSM agents') {
            when { expression { params.ACTION in ['PATCH', 'PROVISION_AND_PATCH'] } }
            steps {
                script {
                    waitForSsmOnline([env.SET1_WEB, env.SET1_APP, env.SET2_WEB, env.SET2_APP])
                }
            }
        }

        stage('Pre-checks (both sets healthy)') {
            when { expression { params.ACTION in ['PATCH', 'PROVISION_AND_PATCH'] } }
            steps {
                script {
                    ['SET1', 'SET2'].each { s -> assertSetHealthy(s) }
                }
            }
        }

        stage('Rolling patch') {
            when { expression { params.ACTION in ['PATCH', 'PROVISION_AND_PATCH'] } }
            steps {
                script {
                    def sets = (params.TARGET_SET == 'BOTH') ? ['SET1', 'SET2'] : [params.TARGET_SET]
                    for (s in sets) {
                        patchSet(s)
                    }
                }
            }
        }

        stage('Final verification') {
            when { expression { params.ACTION in ['PATCH', 'PROVISION_AND_PATCH'] } }
            steps {
                script {
                    ['SET1', 'SET2'].each { s -> assertSetHealthy(s) }
                    echo 'Both sets are healthy and back in rotation.'
                }
            }
        }
    }

    post {
        always {
            // The binary plan can contain sensitive values - never keep it
            sh 'rm -f terraform/tfplan || true'
        }
        failure {
            echo 'Pipeline FAILED. If a patch stage failed, that set is intentionally left OUT of rotation (peer set is serving traffic). Investigate, then re-run PATCH or re-register manually.'
        }
        aborted {
            script {
                // Never leave a set drained after an abort
                if (env.SET1_WEB && env.WEB_TG_ARN) {
                    safeRestoreAll()
                }
            }
        }
    }
}

// ============================================================
// Terraform helpers
// ============================================================

def tfVarArgs() {
    return "-var-file=envs/${params.ENVIRONMENT}.tfvars " +
           "-var=region=${env.AWS_REGION} " +
           "-var=environment=${params.ENVIRONMENT} " +
           "-var=project=${env.PROJECT}"
}

def tfOut(String name) {
    return sh(returnStdout: true, script: "cd terraform && terraform output -raw ${name}").trim()
}

// ============================================================
// Patch helpers
// ============================================================

def setInfo(String s) {
    return (s == 'SET1')
        ? [name: 'SET1', web: env.SET1_WEB, app: env.SET1_APP, peer: 'SET2']
        : [name: 'SET2', web: env.SET2_WEB, app: env.SET2_APP, peer: 'SET1']
}

def run(String cmd) {
    if (params.DRY_RUN) {
        echo "[DRY RUN] ${cmd}"
    } else {
        sh cmd
    }
}

def waitForSsmOnline(List<String> ids) {
    timeout(time: 15, unit: 'MINUTES') {
        waitUntil(initialRecurrencePeriod: 15000) {
            def online = sh(returnStdout: true, script: """
                aws ssm describe-instance-information --region ${env.AWS_REGION} \
                  --filters Key=InstanceIds,Values=${ids.join(',')} \
                  --query "length(InstanceInformationList[?PingStatus=='Online'])" \
                  --output text
            """).trim()
            echo "SSM online: ${online}/${ids.size()}"
            return online == ids.size().toString()
        }
    }
}

def assertSetHealthy(String s) {
    def i = setInfo(s)
    echo "Checking health of ${s} (web=${i.web}, app=${i.app})"
    waitForHealthy(env.WEB_TG_ARN, i.web, env.WEB_PORT)
    waitForHealthy(env.APP_TG_ARN, i.app, env.APP_PORT)
}

def targetState(String tgArn, String instanceId, String port) {
    return sh(returnStdout: true, script: """
        aws elbv2 describe-target-health \
          --region ${env.AWS_REGION} \
          --target-group-arn ${tgArn} \
          --targets Id=${instanceId},Port=${port} \
          --query 'TargetHealthDescriptions[0].TargetHealth.State' \
          --output text 2>/dev/null || echo unregistered
    """).trim()
}

def waitForHealthy(String tgArn, String instanceId, String port, int maxMinutes = 10) {
    if (params.DRY_RUN) { echo "[DRY RUN] wait healthy ${instanceId}"; return }
    timeout(time: maxMinutes, unit: 'MINUTES') {
        waitUntil(initialRecurrencePeriod: 15000) {
            def st = targetState(tgArn, instanceId, port)
            echo "${instanceId} in ${tgArn.split('/')[1]}: ${st}"
            return st == 'healthy'
        }
    }
}

def waitForDrained(String tgArn, String instanceId, String port, int maxMinutes = 10) {
    if (params.DRY_RUN) { echo "[DRY RUN] wait drained ${instanceId}"; return }
    timeout(time: maxMinutes, unit: 'MINUTES') {
        waitUntil(initialRecurrencePeriod: 10000) {
            def st = targetState(tgArn, instanceId, port)
            echo "${instanceId} drain state: ${st}"
            return (st == 'unused' || st == 'unregistered' || st == 'None')
        }
    }
}

def deregister(String tgArn, String instanceId, String port) {
    run """aws elbv2 deregister-targets --region ${env.AWS_REGION} \
           --target-group-arn ${tgArn} --targets Id=${instanceId},Port=${port}"""
}

def register(String tgArn, String instanceId, String port) {
    run """aws elbv2 register-targets --region ${env.AWS_REGION} \
           --target-group-arn ${tgArn} --targets Id=${instanceId},Port=${port}"""
}

def runSsmPatch(List<String> instanceIds, String operation) {
    if (params.DRY_RUN) { echo "[DRY RUN] SSM patch ${instanceIds} (${operation})"; return }

    def ids = instanceIds.join(' ')
    def cmdId = sh(returnStdout: true, script: """
        aws ssm send-command --region ${env.AWS_REGION} \
          --document-name "AWS-RunPatchBaseline" \
          --instance-ids ${ids} \
          --parameters 'Operation=${operation},RebootOption=RebootIfNeeded' \
          --comment "Jenkins patch ${env.BUILD_TAG}" \
          --query 'Command.CommandId' --output text
    """).trim()
    echo "SSM CommandId: ${cmdId}"

    for (id in instanceIds) {
        sh """
            aws ssm wait command-executed --region ${env.AWS_REGION} \
              --command-id ${cmdId} --instance-id ${id} || true
        """
        def status = sh(returnStdout: true, script: """
            aws ssm get-command-invocation --region ${env.AWS_REGION} \
              --command-id ${cmdId} --instance-id ${id} \
              --query 'Status' --output text
        """).trim()
        echo "Patch status for ${id}: ${status}"
        if (status != 'Success') {
            error("Patching failed on ${id} (status ${status}). Set left OUT of rotation for investigation.")
        }
    }
}

def waitForInstanceOk(List<String> instanceIds) {
    if (params.DRY_RUN) { echo "[DRY RUN] wait instance-status-ok"; return }
    sh """
        aws ec2 wait instance-status-ok --region ${env.AWS_REGION} \
          --instance-ids ${instanceIds.join(' ')}
    """
}

def patchSet(String s) {
    def i = setInfo(s)
    def peer = setInfo(i.peer)

    stage("${s}: verify peer ${peer.name} healthy") {
        assertSetHealthy(peer.name)
    }

    if (params.MANUAL_APPROVAL) {
        stage("${s}: approval") {
            input message: "Shift traffic to ${peer.name} and patch ${s}?", ok: 'Proceed'
        }
    }

    stage("${s}: shift traffic to ${peer.name}") {
        // Drain web first so no new requests enter this set, then its app tier
        deregister(env.WEB_TG_ARN, i.web, env.WEB_PORT)
        deregister(env.APP_TG_ARN, i.app, env.APP_PORT)
        waitForDrained(env.WEB_TG_ARN, i.web, env.WEB_PORT)
        waitForDrained(env.APP_TG_ARN, i.app, env.APP_PORT)
        echo "${s} is out of rotation. All traffic is now served by ${peer.name}."
        assertSetHealthy(peer.name)
    }

    stage("${s}: patch (${params.PATCH_OPERATION})") {
        runSsmPatch([i.web, i.app], params.PATCH_OPERATION)
        waitForInstanceOk([i.web, i.app])
    }

    stage("${s}: restore traffic") {
        register(env.APP_TG_ARN, i.app, env.APP_PORT)
        register(env.WEB_TG_ARN, i.web, env.WEB_PORT)
        waitForHealthy(env.APP_TG_ARN, i.app, env.APP_PORT)
        waitForHealthy(env.WEB_TG_ARN, i.web, env.WEB_PORT)
        echo "${s} is healthy and back in rotation."
    }
}

def safeRestoreAll() {
    echo 'Aborted: re-registering all instances so no set stays drained.'
    [env.SET1_WEB, env.SET2_WEB].each { register(env.WEB_TG_ARN, it, env.WEB_PORT) }
    [env.SET1_APP, env.SET2_APP].each { register(env.APP_TG_ARN, it, env.APP_PORT) }
}
