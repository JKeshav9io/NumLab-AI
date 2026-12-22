'use strict';

const { prisma } = require('../index');
const logger = require('../../config/logger');
const { AppError, errorCodes } = require('../../common/errors');
const MAX_REPORT_SOURCE_BYTES = 4 * 1024 * 1024;

/**
 * Persists a new deterministic solver run result.
 * @param {Object} data
 * @param {string|null} [data.userId] - Nullable for anonymous solves
 * @param {string} data.method - Method route key (e.g. 'root/bisection')
 * @param {Object} data.inputPayload - Solver input parameters
 * @param {Object} data.outputPayload - Structured solver results & graph data
 * @returns {Promise<{ id: string, createdAt: Date }>}
 */
async function create(data) {
  try {
    const run = await prisma.solverRun.create({
      data: {
        userId: data.userId || null,
        method: data.method,
        inputPayload: data.inputPayload,
        outputPayload: data.outputPayload,
        summaryPayload: {
          method: data.outputPayload.method ?? data.method,
          status: data.outputPayload.status ?? null,
          equation: String(data.inputPayload.equation ?? '').slice(0, 120),
        },
      },
      select: { id: true, createdAt: true },
    });

    return run;
  } catch (error) {
    logger.error({ err: error, method: data.method }, 'Failed to persist solver run in database');
    throw new AppError(
      'Failed to persist solver run',
      500,
      errorCodes.DATABASE_ERROR
    );
  }
}

/**
 * Retrieves paginated solver history for a user, ordered newest first.
 * @param {string} userId
 * @param {Object} [options]
 * @param {number} [options.limit=20]
 * @param {number} [options.offset=0]
 * @returns {Promise<{ runs: Array<Object>, total: number }>}
 */
async function findByUserId(userId, { limit = 20, offset = 0, requestId } = {}) {
  try {
    const started = Date.now();
    // Scan index keys through the offset, then load summaries only for the page.
    // The count and page share a snapshot, even when the page is empty.
    const rows = await prisma.$queryRaw`
      WITH page AS MATERIALIZED (
        SELECT id, created_at FROM solver_runs
        WHERE user_id = ${userId}::uuid
        ORDER BY created_at DESC, id DESC
        LIMIT ${Math.min(Math.max(1, limit), 100)} OFFSET ${Math.max(0, offset)}
      )
      SELECT r.id, r.method, r.summary_payload AS "summaryPayload",
        r.created_at AS "createdAt", totals.total
      FROM (SELECT count(*) AS total FROM solver_runs WHERE user_id = ${userId}::uuid) totals
      LEFT JOIN (page JOIN solver_runs r ON r.id = page.id) ON true
      ORDER BY page.created_at DESC, page.id DESC
    `.finally(() => logger.info({ requestId, operation: 'history.list', elapsedMs: Date.now() - started }, 'DB timing'));

    const total = Number(rows[0].total);
    const runs = rows[0].id === null ? [] : rows.map(({ total: _total, ...run }) => run);
    return { runs, total };
  } catch (error) {
    logger.error({ err: error, userId }, 'Failed to query solver runs for user in database');
    throw new AppError(
      'Failed to query solver runs for user',
      500,
      errorCodes.DATABASE_ERROR
    );
  }
}

/**
 * Retrieves an owned solver run by UUID with explanations visible to its owner.
 * @param {string} id
 * @param {string} userId
 * @returns {Promise<Object|null>}
 */
async function findOwnedRun(id, userId, explanationPage) {
  try {
    return await prisma.solverRun.findUnique({
      where: { id, userId },
      include: {
        aiExplanations: {
          where: { OR: [{ userId }, { userId: null }] },
          orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
          ...(explanationPage && {
            take: explanationPage.limit + 1,
            skip: explanationPage.offset,
          }),
        },
      },
    });
  } catch (error) {
    logger.error({ err: error, id }, 'Failed to query solver run by id in database');
    throw new AppError(
      'Failed to query solver run by id',
      500,
      errorCodes.DATABASE_ERROR
    );
  }
}

async function findOwnedReportRun(id, userId) {
  try {
    // Screen legacy JSON before transferring it to Node, and load only the
    // newest explanation that the report can display.
    const [run] = await prisma.$queryRaw`
      WITH owned AS MATERIALIZED (
        SELECT id, method, user_id, created_at, input_payload, output_payload,
          octet_length(input_payload::text)::bigint + octet_length(output_payload::text)
            > ${MAX_REPORT_SOURCE_BYTES} AS oversized
        FROM solver_runs
        WHERE id = ${id}::uuid AND user_id = ${userId}::uuid
      )
      SELECT r.id, r.method, r.created_at AS "createdAt", r.oversized,
        CASE WHEN NOT r.oversized THEN r.input_payload END AS "inputPayload",
        CASE WHEN NOT r.oversized THEN r.output_payload END AS "outputPayload",
        CASE WHEN NOT r.oversized THEN (
          SELECT jsonb_build_object('focusMode', a.focus_mode, 'responseText', left(a.response_text, 8000),
            'excerpt', length(a.response_text) > 8000)
          FROM ai_explanations a
          WHERE a.solver_run_id = r.id AND (a.user_id IS NULL OR a.user_id = r.user_id)
            AND (a.expires_at IS NULL OR a.expires_at > now())
          ORDER BY a.created_at DESC, a.id DESC
          LIMIT 1
        ) END AS "latestExplanation"
      FROM owned r
    `;
    return run ?? null;
  } catch (error) {
    logger.error({ err: error, operation: 'report.lookup' }, 'Failed to query owned report data');
    throw new AppError('Failed to retrieve report data', 500, errorCodes.DATABASE_ERROR);
  }
}

module.exports = {
  create,
  findByUserId,
  findOwnedRun,
  findOwnedReportRun,
};
