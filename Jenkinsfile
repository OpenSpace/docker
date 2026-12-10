// Docker image pipeline
//
// Builds every `build/<name>.Dockerfile` as an image called `openspace-<name>` on every
// machine with the `linux-docker` label, which is where the OpenSpace pipeline expects to
// find them. Only builds of the master branch replace these images. Every other branch
// and every PR only checks that the images still build and does not touch the images
// that are in use
//
// Required plugins: Pipeline, Git, Pipeline Utility Steps, Workspace Cleanup

def deploy = env.BRANCH_NAME == 'master'

// All images share a single volume for their vcpkg binary caches, but every image keeps
// its binaries in its own subfolder so that the different distribution/compiler
// combinations never read each other's binaries. This has to match the volume and folders
// that the OpenSpace pipeline mounts into its containers
def cacheVolume = 'vcpkg-cache'
def cacheMount = '/mnt/vcpkg-cache'

//
// Pipeline start
//

// Every machine needs its own copy of every image, so instead of letting Jenkins pick any
// machine with the label, every one of them that is currently online gets its own branch
def machines = nodesByLabel(label: 'linux-docker')
if (machines.isEmpty()) {
  error('No machine with the label `linux-docker` is online')
}

def builds = [:]

for (machine in machines) {
  // Copy the loop variable, so that every closure captures its own machine
  def nodeName = machine

  builds[nodeName] = {
    node(nodeName) {
      def dockerfiles = []
      stage("${nodeName}/scm") {
        checkout scm
        dockerfiles = sh(
          script: 'basename -s .Dockerfile build/*.Dockerfile',
          label: 'Find Dockerfiles',
          returnStdout: true
        ).tokenize('\n')
      }

      for (dockerfile in dockerfiles) {
        def image = "openspace-${dockerfile}"

        // A failing image marks the build as failed, but the remaining images are still
        // built. As Docker only moves the tag once a build has succeeded, the machine
        // keeps using the previous version of a failed image
        stage("${nodeName}/${dockerfile}") {
          catchError(buildResult: 'FAILURE', stageResult: 'FAILURE') {
            if (deploy) {
              sh(
                script: "docker build --pull --tag ${image} --file build/${dockerfile}.Dockerfile build",
                label: 'Build image'
              )

              // vcpkg refuses to start if the binary cache folder does not exist
              sh(
                script: "docker run --rm --entrypoint mkdir --volume ${cacheVolume}:${cacheMount} ${image} -p ${cacheMount}/${dockerfile}",
                label: 'Prepare vcpkg cache'
              )
            }
            else {
              // Without a tag, the image is left dangling and is removed again below
              sh(
                script: "docker build --pull --file build/${dockerfile}.Dockerfile build",
                label: 'Build image'
              )
            }
          }
        }
      }

      stage("${nodeName}/cleanup") {
        // Removes the untagged test images as well as previous versions of the images that
        // were replaced by this build. The layer cache is kept so that the next build of
        // an unchanged Dockerfile is fast
        sh(script: 'docker image prune --force', label: 'Remove dangling images')
      }
      cleanWs()
    } // node(nodeName)
  }
}

parallel builds
