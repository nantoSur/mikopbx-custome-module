<?php

namespace MikoPBX\AdminCabinet\Controllers;

/**
 * Live Calls monitor.
 *
 * Read-only real-time view of the calls currently handled by Asterisk.
 * Data comes from the public REST endpoint pbx-status:getActiveChannels.
 */
class LiveCallsController extends BaseController
{
    public function indexAction(): void
    {
        $this->view->represent = $this->translation->_('mm_LiveCalls');
    }
}
