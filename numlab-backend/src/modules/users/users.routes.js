'use strict';

const express = require('express');
const usersController = require('./users.controller');
const authenticate = require('../../common/middleware/authenticate');
const { asyncHandler } = require('../../common/utils');
const { limitUser, withConcurrency } = require('../../common/middleware/rateLimiter');

const router = express.Router();

// All user profile and history routes require authentication
router.get('/me', authenticate, limitUser('profileRead'), asyncHandler(usersController.getMe));
router.patch('/me', authenticate, limitUser('profileWrite'), asyncHandler(usersController.updateName));
router.get('/me/history', authenticate, limitUser('historyList'),
  withConcurrency('historyWork', usersController.getHistory, 'historyPerUser'));
router.get('/me/history/:runId', authenticate, limitUser('historyDetail'),
  withConcurrency('historyWork', usersController.getRunById, 'historyPerUser'));

module.exports = router;
