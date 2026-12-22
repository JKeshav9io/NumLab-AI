'use strict';

const express = require('express');
const { limitActor, withConcurrency } = require('../../common/middleware/rateLimiter');
const optionalAuthenticate = require('../../common/middleware/optionalAuthenticate');
const explanationsController = require('./explanations.controller');

const router = express.Router();

router.use(optionalAuthenticate);

const limitExplanation = limitActor('explainUser', 'explainGuest');
router.post('/', limitExplanation, withConcurrency('explainWork', explanationsController.explain, 'explainPerClient'));
router.post('/stream', limitExplanation, withConcurrency('explainWork', explanationsController.stream, 'explainPerClient'));

module.exports = router;
