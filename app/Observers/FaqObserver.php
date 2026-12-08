<?php

namespace App\Observers;

use App\Models\Faq;
use App\Support\CacheKeys;

class FaqObserver
{
    public function saved(Faq $faq): void
    {
        CacheKeys::flushHome();
    }

    public function deleted(Faq $faq): void
    {
        CacheKeys::flushHome();
    }
}
