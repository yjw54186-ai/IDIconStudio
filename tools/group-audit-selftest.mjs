#!/usr/bin/env node
/* 全 API 群聊审计入口：旧网页群聊审计已随旧引擎删除，
   现统一运行 api-group-selftest（主持人选人/@/互@/失败/插话/UI）。 */
await import("./api-group-selftest.mjs");
