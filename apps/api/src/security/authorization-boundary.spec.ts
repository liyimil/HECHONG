import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';

function filesUnder(directory: string): string[] {
  return readdirSync(directory).flatMap((name) => {
    const path = join(directory, name);
    return statSync(path).isDirectory() ? filesUnder(path) : [path];
  });
}

describe('HTTP authorization boundary', () => {
  it('requires every non-public controller to declare access-token or internal-secret protection', () => {
    const sourceRoot = join(__dirname, '..');
    const controllers = filesUnder(sourceRoot).filter((path) => path.endsWith('.controller.ts'));
    const publicControllers = new Set(['auth/auth.controller.ts', 'health/health.controller.ts']);

    for (const path of controllers) {
      const normalized = relative(sourceRoot, path).replaceAll('\\', '/');
      const source = readFileSync(path, 'utf8');
      if (publicControllers.has(normalized)) continue;
      if (source.includes("@Controller('internal/")) {
        expect(source).toContain("@Headers('x-internal-admin-secret')");
      } else {
        expect(source).toContain('@UseGuards(AccessTokenGuard)');
      }
    }
  });
});
