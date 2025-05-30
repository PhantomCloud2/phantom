import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

class PrivacyPolicyPage extends StatefulWidget {
  const PrivacyPolicyPage({super.key});

  @override
  State<PrivacyPolicyPage> createState() => _PrivacyPolicyPageState();
}

class _PrivacyPolicyPageState extends State<PrivacyPolicyPage> {
  PackageInfo? p;
  final String location = '新加坡';

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    final cur = await PackageInfo.fromPlatform();

    setState(() {
      p = cur;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('隐私政策'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '隐私政策',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
              '${p?.appName} 尊重并全力保护用户隐私。我们希望您了解我们收集的信息，不收集的信息以及我们如何收集、使用和存储信息。我们不收集您的活动日志，包括不记录浏览历史记录、流量数据、数据内容或 DNS 查询。我们也从不存储连接日志，这意味着您的 IP 地址、连接时间或会话持续时间都不会记录日志。',
            ),
            const SizedBox(height: 16),
            const Text(
              '同意',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              '我们非常注重用户隐私，因此制定隐私政策。请您仔细阅读这些隐私政策的内容，以协助本平台为您提供满意的服务。本政策内容涵盖本平台如何经由使用本平台而收集所得的个人资料。',
            ),
            const SizedBox(height: 16),
            const Text('使用本平台服务，即表示您已同意接受本平台的隐私政策，并同意本平台按照以下政策收集个人资料及使用方法。'),
            const SizedBox(height: 16),
            const Text(
              '信息收集',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
                '当您注册本平台时，您可以选择填写邮箱，但是邮箱不是必须的，不填写也不会影响账号注册。我们非常尊重用户个人信息，不会为满足第三方营销目的而向其出售或出租您的任何信息。我们可能会在下列情况下将您的信息与第三方共享：'),
            const SizedBox(height: 16),
            const Text(
                '比如说，我们在使用第三方平台工具来分析用户数据时可能会使用您的信息。我们会通过您提供的联系方式向您发送服务通知以及对您的客服请求作出回应。您可以登录本平台修改您的个人资料。'),
            const SizedBox(height: 16),
            Text('${p?.appName} 使用您的电子邮件地址的原因如下：'),
            const SizedBox(height: 16),
            const Text('  ●  提供指向我们应用程序的链接，包括密码重置电子邮件；'),
            const Text('  ●  与您交流有关您的 VPN 服务或响应您的交流；'),
            const Text('  ●  发送营销信息，您可以按照这些电子邮件中所述的退出程序选择不接收营销电子邮件。'),
            const SizedBox(height: 16),
            Text('${p?.appName} 仅将您的个人信息用于本隐私政策中列出的目的，我们不会将您的个人信息出售给第三方。'),
            const SizedBox(height: 16),
            const Text(
              '信息传输',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
                '我们的服务遍布全球，因此，您的数据将通过我们的全球服务器传输，这些服务器可能不在您居住的国家。我们依靠某些第三方服务提供商来使我们能够为您提供我们的服务。每当我们传输您的信息时，我们都会采取措施对其进行保护。'),
            const SizedBox(height: 16),
            const Text('您承认并了解，您的信息将按照说明进行信息传输，这是提供我们的服务并遵守我们的服务条款所必需的。'),
            const SizedBox(height: 16),
            const Text(
              '信息安全',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
                '您也有责任保护及妥善存放个人资料，避免通过任何途径（包括电话以及电邮）向其他人分享或公开您在本平台的登录密码。'),
            const SizedBox(height: 16),
            Text(
                '必要时，我们会使用强大的加密算法来安全地保护所有公钥和私钥以及密码。采取了适当的安全措施来保护此信息，防止未经授权的访问，未经授权的更改，破坏或泄露数据。${p?.appName} 员工，承包商和代理商对个人信息的访问受到限制。这些员工要求提供信息以运营、发展或改善我们的服务，但受保密义务的约束。如果不履行这些义务，他们可能会受到纪律处分，包括解雇和刑事起诉。'),
            const SizedBox(height: 16),
            const Text(
              '第三方网站',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
                '${p?.appName} 的网站可能包含指向其他第三方网站的链接。请了解并理解，我们不控制他们如何操作其隐私惯例，我们对此不承担任何责任。'),
            const SizedBox(height: 16),
            const Text(
              '同意和年龄限制',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text('使用网站、内容、应用程序、软件或服务，即表示您同意按照我们的服务条款和隐私政策中所述处理您的信息。'),
            const SizedBox(height: 16),
            const Text('该服务适用于18岁以上的成年人。如果您认为您的孩子已经向我们提供了信息，请立即告知我们。'),
            const SizedBox(height: 16),
            const Text(
              '适用法律',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
                '使您的信息保密是我们的核心使命。为了履行这一使命，${p?.appName} 的注册营业地点是在$location，$location拥有完整的数据保护法规，${p?.appName} 遵守服务器所在地的法律或执法机构的要求。'),
            const SizedBox(height: 16),
            Text('请务必注意，${p?.appName} 不会收集任何 IP 地址、浏览历史记录、流量数据等。'),
            const SizedBox(height: 16),
            const Text(
              '欧盟用户',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
                '${p?.appName} 致力于在全球范围内保护用户隐私，我们现有的做法通过最小化数据收集并确保用户可以控制其个人信息来体现这一点。欧盟（EU）的通用数据保护法规（GDPR）要求我们以特定方式为欧盟用户概述这些做法。'),
            const SizedBox(height: 16),
            const Text('根据 GDPR 的规定，我们会根据以下情况之一收集和处理本隐私政策中概述的数据：'),
            const SizedBox(height: 16),
            const Text('  ●  为了履行我们对用户的合同义务，包括：'),
            const Text('      ○  为向用户提供他们所请求的服务和应用程序。'),
            const Text('      ○  管理用户订阅并处理付款。'),
            const Text('      ○  提供客户支持。'),
            const Text('  ●  为了与我们的业务运营相关的合法利益，包括：'),
            const Text('      ○  提高我们的网站，服务和应用程序的质量，可靠性和有效性。'),
            const Text('      ○  与客户沟通以提供信息并寻求与我们的服务和应用程序有关的反馈。'),
            const Text('  ●  经用户同意，该用户可以随时退出。'),
            const Text(
                '您可以根据 GDPR 行使您的权利，以访问、转移、更正、删除或反对处理您的个人信息，方法是通过“在线客服”与我们联系。'),
            const SizedBox(height: 16),
            const Text(
              '隐私政策的变更',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
                '根据适用的隐私法律和原则，我们可能会不时更改隐私政策，恕不另行通知。您继续使用本网站或服务即表示您接受我们的隐私政策。'),
          ],
        ),
      ),
    );
  }
}
