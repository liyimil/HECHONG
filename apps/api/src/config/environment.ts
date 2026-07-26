import { z } from 'zod';

const environmentSchema = z
  .object({
    NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
    API_HOST: z.string().min(1).default('0.0.0.0'),
    API_PORT: z.coerce.number().int().min(1).max(65_535).default(3000),
    DATABASE_URL: z.string().url(),
    REDIS_URL: z.string().url(),
    JWT_ACCESS_SECRET: z.string().min(32),
    JWT_REFRESH_SECRET: z.string().min(32),
    SMS_CODE_SECRET: z.string().min(32),
    ALIYUN_SMS_ACCESS_KEY_ID: z.string().min(1).optional(),
    ALIYUN_SMS_ACCESS_KEY_SECRET: z.string().min(1).optional(),
    ALIYUN_SMS_SIGN_NAME: z.string().min(1).optional(),
    ALIYUN_SMS_TEMPLATE_CODE: z.string().min(1).optional(),
    OAUTH_IDENTITY_SECRET: z.string().min(32).optional(),
    OAUTH_TOKEN_ENCRYPTION_KEY: z
      .string()
      .regex(/^[a-fA-F0-9]{64}$/)
      .optional(),
    INVITATION_TOKEN_SECRET: z.string().min(32),
    PUSH_TOKEN_SECRET: z.string().min(32),
    PUSH_TOKEN_ENCRYPTION_KEY: z.string().regex(/^[a-fA-F0-9]{64}$/),
    INTERNAL_ADMIN_SECRET: z.string().min(32),
    RATE_LIMIT_SECRET: z.string().min(32),
    TRUST_PROXY_HOPS: z.coerce.number().int().min(0).max(5).default(1),
    ALLOWED_ORIGINS: z.string().default(''),
    APPLE_BUNDLE_ID: z.string().min(1).optional(),
    APPLE_APP_ID: z.coerce.number().int().positive().optional(),
    APPLE_ROOT_CA_PATHS: z.string().min(1).optional(),
    APPLE_ALLOW_SANDBOX: z.enum(['true', 'false']).default('false'),
    APPLE_SIGN_IN_CLIENT_ID: z.string().min(1).optional(),
    APPLE_SIGN_IN_TEAM_ID: z.string().min(1).optional(),
    APPLE_SIGN_IN_KEY_ID: z.string().min(1).optional(),
    APPLE_SIGN_IN_PRIVATE_KEY_BASE64: z.string().min(1).optional(),
    WECHAT_APP_ID: z.string().min(1).optional(),
    WECHAT_APP_SECRET: z.string().min(1).optional(),
    S3_ENDPOINT: z.string().url().optional(),
    S3_REGION: z.string().min(1).optional(),
    S3_BUCKET: z.string().min(3).optional(),
    S3_ACCESS_KEY_ID: z.string().min(1).optional(),
    S3_SECRET_ACCESS_KEY: z.string().min(1).optional(),
    S3_FORCE_PATH_STYLE: z.enum(['true', 'false']).default('false'),
    LOG_LEVEL: z.enum(['fatal', 'error', 'warn', 'info', 'debug', 'trace']).default('info'),
  })
  .superRefine((environment, context) => {
    const wechat = [environment.WECHAT_APP_ID, environment.WECHAT_APP_SECRET];
    if (wechat.some(Boolean) && !wechat.every(Boolean)) {
      context.addIssue({
        code: 'custom',
        path: ['WECHAT_APP_ID'],
        message: 'WECHAT_APP_ID and WECHAT_APP_SECRET must be configured together',
      });
    }
    const apple = [
      environment.APPLE_SIGN_IN_CLIENT_ID,
      environment.APPLE_SIGN_IN_TEAM_ID,
      environment.APPLE_SIGN_IN_KEY_ID,
      environment.APPLE_SIGN_IN_PRIVATE_KEY_BASE64,
    ];
    if (apple.some(Boolean) && !apple.every(Boolean)) {
      context.addIssue({
        code: 'custom',
        path: ['APPLE_SIGN_IN_CLIENT_ID'],
        message: 'all Sign in with Apple server credentials must be configured together',
      });
    }
    const aliyunSms = [
      environment.ALIYUN_SMS_ACCESS_KEY_ID,
      environment.ALIYUN_SMS_ACCESS_KEY_SECRET,
      environment.ALIYUN_SMS_SIGN_NAME,
      environment.ALIYUN_SMS_TEMPLATE_CODE,
    ];
    if (aliyunSms.some(Boolean) && !aliyunSms.every(Boolean)) {
      context.addIssue({
        code: 'custom',
        path: ['ALIYUN_SMS_ACCESS_KEY_ID'],
        message:
          'all Aliyun SMS credentials (ACCESS_KEY_ID, ACCESS_KEY_SECRET, SIGN_NAME, TEMPLATE_CODE) must be configured together',
      });
    }
    if ((wechat.every(Boolean) || apple.every(Boolean)) && !environment.OAUTH_IDENTITY_SECRET) {
      context.addIssue({
        code: 'custom',
        path: ['OAUTH_IDENTITY_SECRET'],
        message: 'a distinct OAUTH_IDENTITY_SECRET is required when OAuth is enabled',
      });
    }
    if (
      (wechat.every(Boolean) || apple.every(Boolean)) &&
      !environment.OAUTH_TOKEN_ENCRYPTION_KEY
    ) {
      context.addIssue({
        code: 'custom',
        path: ['OAUTH_TOKEN_ENCRYPTION_KEY'],
        message: 'a distinct OAUTH_TOKEN_ENCRYPTION_KEY is required when OAuth is enabled',
      });
    }
  });

export type Environment = z.infer<typeof environmentSchema>;

export function parseEnvironment(source: NodeJS.ProcessEnv = process.env): Environment {
  const result = environmentSchema.safeParse(source);

  if (!result.success) {
    const problems = result.error.issues
      .map((issue) => `${issue.path.join('.') || 'environment'}: ${issue.message}`)
      .join('; ');
    throw new Error(`Invalid environment configuration: ${problems}`);
  }

  return result.data;
}
