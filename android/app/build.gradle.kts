plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.flutter_application_1"
    compileSdkVersion(34)  // 更新为34以支持依赖库
    ndkVersion = "27.0.12077973"  // 更新为插件要求的NDK版本

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_1_8
        targetCompatibility = JavaVersion.VERSION_1_8
    }

    kotlinOptions {
        jvmTarget = "1.8"
    }

    sourceSets {
        getByName("main") {
            java {
                srcDirs("src/main/kotlin")
            }
        }
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.flutter_application_1"
        // You can update the following values to match your application needs.
        // For more information, see: https://docs.flutter.dev/deployment/android#reviewing-the-gradle-build-configuration.
        minSdkVersion(21)
        targetSdkVersion(34)  // 更新为与compileSdk一致
        versionCode = 1
        versionName = "1.0"
    }

    buildTypes {
        getByName("debug") {
            // 调试版本不启用资源缩减和代码缩减
            isMinifyEnabled = false
            isShrinkResources = false
        }
        
        getByName("release") {
            // 发布版本也禁用资源缩减和代码缩减，避免编译问题
            isMinifyEnabled = false
            isShrinkResources = false
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("org.jetbrains.kotlin:kotlin-stdlib-jdk7:1.7.10")
}
