import type { OpenNextConfig } from "@opennextjs/aws/types/open-next.js";

// BFF/SSR Lambda 用の OpenNext 設定（docs/specs/bff-ssr-artifact-and-static-assets.md AC-2）。
// キャッシュ・タグ・キューは dummy にし、S3・DynamoDB・SQS を要さない構成にする（D-4）。
// ラッパーと変換器は、版を上げても組み合わせが変わらないよう明示する（D-7）。
const config = {
  default: {
    override: {
      wrapper: "aws-lambda",
      converter: "aws-apigw-v2",
      incrementalCache: "dummy",
      tagCache: "dummy",
      queue: "dummy",
    },
  },
} satisfies OpenNextConfig;

export default config;
