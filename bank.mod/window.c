#include "blitz.h"
#include <string.h>

extern struct BBClass_brl_bank_TBank brl_bank_TBank;

struct brl_bank_TBank_obj *brl_bank_window(BBBYTE *base) {
    BBClass *type = (BBClass *)&brl_bank_TBank;
    unsigned int size = type->instance_size;
    /* Static windows only need Delete's lock assertion in debug builds. */
#ifdef NDEBUG
    int flags = 0;
#else
    int flags = BBGC_FINALIZE;
#endif
    BBObject *window = bbGCAllocObject(size + (base ? sizeof(base) : 0), type, flags);
    type->ctor(window);
    /* Keep the allocation base visible to the collector for offset windows. */
    if (base) memcpy((char *)window + size, &base, sizeof(base));
    return (struct brl_bank_TBank_obj *)window;
}
