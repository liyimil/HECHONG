import type { Request, Response } from 'express';
import {
  ArgumentsHost,
  Catch,
  HttpException,
  HttpStatus,
  type ExceptionFilter,
} from '@nestjs/common';

interface ErrorBody {
  error: {
    code: string;
    message: string;
    details?: unknown;
    requestId?: string;
  };
}

@Catch()
export class HttpExceptionFilter implements ExceptionFilter {
  catch(exception: unknown, host: ArgumentsHost): void {
    const context = host.switchToHttp();
    const response = context.getResponse<Response>();
    const request = context.getRequest<Request>();
    const isHttpException = exception instanceof HttpException;
    const status: number = isHttpException
      ? exception.getStatus()
      : HttpStatus.INTERNAL_SERVER_ERROR;
    const exceptionResponse = isHttpException ? exception.getResponse() : undefined;
    const structuredResponse =
      typeof exceptionResponse === 'object' && exceptionResponse !== null
        ? (exceptionResponse as Record<string, unknown>)
        : undefined;
    const structuredCode = structuredResponse?.code;
    const structuredMessage = structuredResponse?.message;
    const body: ErrorBody = {
      error: {
        code:
          isHttpException && typeof structuredCode === 'string'
            ? structuredCode
            : isHttpException
              ? `HTTP_${status}`
              : 'INTERNAL_ERROR',
        message:
          isHttpException && typeof structuredMessage === 'string'
            ? structuredMessage
            : isHttpException
              ? exception.message
              : '服务器暂时无法处理该请求',
      },
    };

    if (structuredResponse?.details !== undefined) {
      body.error.details = structuredResponse.details;
    }

    const requestId = response.locals.requestId as string | undefined;
    if (status === 409 && structuredCode === 'TASK_ALREADY_COMPLETED') {
      response.locals.completionDuplicateBlocked = true;
    }
    if (requestId) {
      body.error.requestId = requestId;
    }

    if (!isHttpException) {
      // Do not serialize the exception or request body; they may contain sensitive care data.
      console.error('Unhandled request error', {
        method: request.method,
        path: request.path,
        requestId,
        exceptionName: exception instanceof Error ? exception.name : 'UnknownException',
      });
    }

    response.status(status).json(body);
  }
}
