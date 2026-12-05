
#include "blitz.h"

#define REG_GROW 256

int bbCountInstances = 0;
int bbCountInstanceTotals = 0;

static BBClass **reg_base=NULL,**reg_put=NULL,**reg_end=NULL;
static BBInterface **ireg_base=NULL,**ireg_put=NULL,**ireg_end=NULL;
static BBDebugScope **sreg_base=NULL,**sreg_put=NULL,**sreg_end=NULL;
static BBDebugScope **ereg_base=NULL,**ereg_put=NULL,**ereg_end=NULL;

static BBDebugScope debugScope={
	BBDEBUGSCOPE_USERTYPE,
	"Object",
	{
		{
			BBDEBUGDECL_END,
			"",
			"",
			.var_address=(void*)0,
			(void (*)(void**))0
		}
	}
};

BBClass bbObjectClass={
	0,				//super
	bbObjectFree,   //free
	&debugScope,	//debug_scope
	8,				//instance_size
	
	bbObjectCtor,
	bbObjectDtor,
	bbObjectToString,
	bbObjectCompare,
	bbObjectSendMessage,
	bbObjectHashCode,
	bbObjectEquals,
	0,             //interface
	0,             //extra
	0,             //obj_size
	0,             //instance_count
	sizeof(void*)  //fields_offset
};

BBObject bbNullObject={
	0			//clas
	//BBGC_MANYREFS	//refs
};

BBObject *bbObjectNew( BBClass *clas ){
	int flags=( clas->dtor!=bbObjectDtor ) ? BBGC_FINALIZE : 0;
	BBObject *o=(BBObject*)bbGCAllocObject( clas->instance_size,clas,flags );
	clas->ctor( o );
	return o;
}

BBObject *bbObjectAtomicNew( BBClass *clas ){
	int flags=( clas->dtor!=bbObjectDtor ) ? BBGC_FINALIZE | BBGC_ATOMIC : BBGC_ATOMIC;
	BBObject *o=(BBObject*)bbGCAllocObject( clas->instance_size,clas,flags );
	clas->ctor( o );
	return o;
}

BBObject *bbObjectNewNC( BBClass *clas ){
	int flags=( clas->dtor!=bbObjectDtor ) ? BBGC_FINALIZE : 0;
	BBObject *o=(BBObject*)bbGCAllocObject( clas->instance_size,clas,flags );
	return o;
}

BBObject *bbObjectAtomicNewNC( BBClass *clas ){
	int flags=( clas->dtor!=bbObjectDtor ) ? BBGC_FINALIZE | BBGC_ATOMIC : BBGC_ATOMIC;
	BBObject *o=(BBObject*)bbGCAllocObject( clas->instance_size,clas,flags );
	return o;
}

void bbObjectFree( BBObject *o ){
	BBClass *clas=o->clas;

	if (bbCountInstances && !bbCountInstanceTotals) {
		bbAtomicAddUnsigned(&clas->instance_count, -1);
	}

	clas->dtor( o );
}

void bbObjectCtor( BBObject *o ){
	o->clas=&bbObjectClass;
}

void bbObjectDtor( BBObject *o ){
}

BBString *bbObjectToString( BBObject *o ){
	char buf[32];
	sprintf( buf,"%p",o );
	return bbStringFromCString( buf );
}

int bbObjectCompare( BBObject *x,BBObject *y ){
	uintptr_t left=(uintptr_t)x;
	uintptr_t right=(uintptr_t)y;
	if( left<right ) return -1;
	if( left>right ) return 1;
	return 0;
}

int bbObjectEquals( BBObject *x,BBObject *y ){
	return x == y;
}

BBObject *bbObjectSendMessage( BBObject * o, BBObject *m,BBObject *s ){
	return &bbNullObject;
}

static inline BBUINT bb_mix32(BBUINT x) {
    x ^= x >> 16;
    x *= 0x85ebca6bU;
    x ^= x >> 13;
    x *= 0xc2b2ae35U;
    x ^= x >> 16;
    return x;
}

static inline BBUINT bb_mix64_to_32(BBULONG x) {
    x ^= x >> 30; x *= 0xbf58476d1ce4e5b9ULL;
    x ^= x >> 27; x *= 0x94d049bb133111ebULL;
    x ^= x >> 31;
    return (BBUINT)(x ^ (x >> 32));
}

BBUINT bbObjectHashCode( BBObject *o ){
	uintptr_t p = (uintptr_t)o;

#if INTPTR_MAX == INT64_MAX
    return bb_mix64_to_32((uint64_t)p);
#else
    return bb_mix32((uint32_t)p);
#endif
}

void bbObjectReserved(){
	bbExThrowCString( "Illegal call to reserved method" );
}

BBObject *bbManagedObjectAssert( BBObject *o ){
#ifdef BMX_DEBUG
	if( !o ) bbExThrowCString( "Compiler-generated managed Object contains C NULL" );
#endif
	return o;
}

BBString *bbManagedStringAssert( BBString *s ){
#ifdef BMX_DEBUG
	if( !s ) bbExThrowCString( "Compiler-generated managed String contains C NULL" );
	if( s->clas!=(BBClass*)&bbStringClass ) bbExThrowCString( "Compiler-generated managed String contains an invalid sentinel or object kind" );
#endif
	return s;
}

BBArray *bbManagedArrayAssert( BBArray *a ){
#ifdef BMX_DEBUG
	if( !a ) bbExThrowCString( "Compiler-generated managed Array contains C NULL" );
	if( a->clas!=(BBClass*)&bbArrayClass ) bbExThrowCString( "Compiler-generated managed Array contains an invalid sentinel or object kind" );
#endif
	return a;
}

BBObject *bbObjectStringcast( BBObject *o ){
#ifdef BMX_DEBUG
	o=bbManagedObjectAssert( o );
#endif
	if (o->clas == (BBClass *)&bbStringClass) {
		return o;
	} else {
		return (BBObject *)&bbEmptyString;
	}
}

int bbObjectIsString( BBObject *o ){
#ifdef BMX_DEBUG
	o=bbManagedObjectAssert( o );
#endif
	return o->clas == (BBClass *)&bbStringClass;
}

BBObject *bbObjectArraycast( BBObject *o ){
#ifdef BMX_DEBUG
	o=bbManagedObjectAssert( o );
#endif
	if (o->clas == (BBClass *)&bbArrayClass) {
		return o;
	} else {
		return (BBObject *)&bbEmptyArray;
	}
}

int bbObjectIsArray( BBObject *o ){
#ifdef BMX_DEBUG
	o=bbManagedObjectAssert( o );
#endif
	return o->clas == (BBClass *)&bbArrayClass;
}

BBObject *bbObjectDowncast( BBObject *o,BBClass *t ){
#ifdef BMX_DEBUG
	o=bbManagedObjectAssert( o );
	if( !t ) bbExThrowCString( "Compiler-generated managed Type cast contains a C NULL descriptor" );
#endif
	BBClass *p=o->clas;
	while( p && p!=t ) p=p->super;
	return p ? o : (t==(BBClass *)&bbStringClass) ? (BBObject *)&bbEmptyString : (t==(BBClass *)&bbArrayClass) ? (BBObject *)&bbEmptyArray : &bbNullObject;
}

void bbObjectRegisterType( BBClass *clas ){
	if( reg_put==reg_end ){
		int len=reg_put-reg_base,new_len=len+REG_GROW;
		reg_base=(BBClass**)bbMemExtend( reg_base,len*sizeof(BBClass*),new_len*sizeof(BBClass*) );
		reg_end=reg_base+new_len;
		reg_put=reg_base+len;
	}
	*reg_put++=clas;
}

BBClass **bbObjectRegisteredTypes( int *count ){
	*count=reg_put-reg_base;
	return reg_base;
}

typedef struct {
    BBClass *clas;
    int count;
} ClassCount;

static int cmpClassCount(const void *a, const void *b) {
    const ClassCount *ca = (const ClassCount *)a;
    const ClassCount *cb = (const ClassCount *)b;

    if (ca->count != cb->count) {
        return (cb->count - ca->count);
    }

	return strcmp(ca->clas->debug_scope->name, cb->clas->debug_scope->name);
}

void bbObjectDumpInstanceCounts(char * buf, int size, int includeZeros) {
    int i;
    int count = 0;
    int offset = 0;
    BBClass **classes = bbObjectRegisteredTypes(&count);

    // allocate array for all classes plus String/Array
    ClassCount *list = malloc((count + 2) * sizeof(ClassCount));
    int n = 0;

    // add bbStringClass if wanted
    if (bbStringClass.instance_count > 0 || includeZeros) {
        list[n].clas = (BBClass*)&bbStringClass;
        list[n].count = bbStringClass.instance_count;
        n++;
    }
    // add bbArrayClass if wanted
    if (bbArrayClass.instance_count > 0 || includeZeros) {
        list[n].clas = (BBClass*)&bbArrayClass;
        list[n].count = bbArrayClass.instance_count;
        n++;
    }
    // add all other classes
    for (i = 0; i < count; i++) {
        if (classes[i]->instance_count > 0 || includeZeros) {
            list[n].clas = classes[i];
            list[n].count = classes[i]->instance_count;
            n++;
        }
    }

    qsort(list, n, sizeof(ClassCount), cmpClassCount);

    offset += snprintf(buf + offset, size - offset, "=== Instance count dump (%4d) ===\n", count);

    for (i = 0; i < n && offset < size; i++) {
        offset += snprintf(buf + offset, size - offset, "%s\t%d\n", list[i].clas->debug_scope->name, list[i].count);
    }

    if (offset < size) {
        snprintf(buf + offset, size - offset, "===  End  ===\n");
    }

    free(list);
}

void bbObjectRegisterInterface( BBInterface * ifc ){
	if( ireg_put==ireg_end ){
		int len=ireg_put-ireg_base,new_len=len+REG_GROW;
		ireg_base=(BBInterface**)bbMemExtend( ireg_base,len*sizeof(BBInterface*),new_len*sizeof(BBInterface*) );
		ireg_end=ireg_base+new_len;
		ireg_put=ireg_base+len;
	}
	*ireg_put++=ifc;
}

BBInterface **bbObjectRegisteredInterfaces( int *count ){
	*count=ireg_put-ireg_base;
	return ireg_base;
}

BBObject * bbInterfaceDowncast(BBOBJECT o, BBINTERFACE ifc) {
	int i;
#ifdef BMX_DEBUG
	o=bbManagedObjectAssert( o );
	if( !ifc ) bbExThrowCString( "Compiler-generated Interface cast contains a C NULL descriptor" );
#endif

	BBCLASS superclas = o->clas;

	while (superclas) {
		BBCLASS clas = superclas;
		superclas = clas->super;

		BBINTERFACETABLE table = clas->itable;
		if (table) {
			BBINTERFACEOFFSETS offsets = table->ifc_offsets;
			for (i = table->ifc_size; i; i--) {
				if (offsets->ifc == ifc) {
					return o;
				}
				offsets++;
			}
		}
	}

	return &bbNullObject;
}

void * bbObjectInterface(BBOBJECT o, BBINTERFACE ifc) {
	int i;
#ifdef BMX_DEBUG
	o=bbManagedObjectAssert( o );
	if( !ifc ) bbExThrowCString( "Compiler-generated Interface dispatch contains a C NULL descriptor" );
#endif

	BBCLASS superclas = o->clas;

	while (superclas) {
		BBCLASS clas = superclas;
		superclas = clas->super;

		BBINTERFACETABLE table = clas->itable;
		if (table) {
			BBINTERFACEOFFSETS offsets = table->ifc_offsets;
			for (i = table->ifc_size; i; i--) {
				if (offsets->ifc == ifc) {
					return (char*) table->ifc_vtable + offsets->offset;
				}
				offsets++;
			}
		}
	}

	return &bbNullObject;
}

static struct avl_root *struct_root = 0;

int struct_node_compare(const void *x, const void *y) {

        struct struct_node * node_x = (struct struct_node *)x;
        struct struct_node * node_y = (struct struct_node *)y;

        return strcmp(node_x->scope->name, node_y->scope->name);
}

void bbObjectRegisterStruct( BBDebugScope *p ) {
	struct struct_node * node = (struct struct_node *)malloc(sizeof(struct struct_node));
	node->scope = p;
	
	struct struct_node * old_node = (struct struct_node *)avl_map(&node->link, struct_node_compare, &struct_root);
	if (&node->link != &old_node->link) {
		// this object already exists here...
		// delete the new node, since we don't need it
		// note : should never happen as structs should only ever be registered once.
		free(node);
	}
	
	if( sreg_put==sreg_end ){
		int len=sreg_put-sreg_base,new_len=len+REG_GROW;
		sreg_base=(BBDebugScope**)bbMemExtend( sreg_base,len*sizeof(BBDebugScope*),new_len*sizeof(BBDebugScope*) );
		sreg_end=sreg_base+new_len;
		sreg_put=sreg_base+len;
	}
	*sreg_put++=p;
}

BBDebugScope **bbObjectRegisteredStructs( int *count ) {
	*count = sreg_put-sreg_base;
	return sreg_base;
}

BBDebugScope * bbObjectStructInfo( char * name ) {
	// create something to look up
	struct struct_node node;
	BBDebugScope scope;
	scope.name = name;
	node.scope = &scope;
	
	struct struct_node * found = (struct struct_node *)tree_search((struct tree_root_np *)&node, struct_node_compare, (struct tree_root_np *)struct_root);

	if (found) {
		return found->scope;
	}
	
	return 0;
}

BBObject * bbNullObjectTest( BBObject *o ) {
#ifdef BMX_DEBUG
	o=bbManagedObjectAssert( o );
#endif
	if (o == &bbNullObject) brl_blitz_NullObjectError();
	return o;
}

int bbIsNullObject( BBObject *o ) {
	return o == &bbNullObject || o == (BBObject*)&bbEmptyArray || o == (BBObject*)&bbEmptyString;
}

static struct avl_root *enum_root = 0;

int enum_node_compare(const void *x, const void *y) {

        struct enum_node * node_x = (struct enum_node *)x;
        struct enum_node * node_y = (struct enum_node *)y;

        return strcmp(node_x->scope->name, node_y->scope->name);
}

void bbObjectRegisterEnum( BBDebugScope *p ) {
	struct enum_node * node = (struct enum_node *)malloc(sizeof(struct enum_node));
	node->scope = p;
	
	struct enum_node * old_node = (struct enum_node *)avl_map(&node->link, enum_node_compare, &enum_root);
	if (&node->link != &old_node->link) {
		// this object already exists here...
		// delete the new node, since we don't need it
		// note : should never happen as structs should only ever be registered once.
		free(node);
	}
	
	if( ereg_put==ereg_end ){
		int len=ereg_put-ereg_base,new_len=len+REG_GROW;
		ereg_base=(BBDebugScope**)bbMemExtend( ereg_base,len*sizeof(BBDebugScope*),new_len*sizeof(BBDebugScope*) );
		ereg_end=ereg_base+new_len;
		ereg_put=ereg_base+len;
	}
	*ereg_put++=p;
}

BBDebugScope **bbObjectRegisteredEnums( int *count ) {
	*count = ereg_put-ereg_base;
	return ereg_base;
}

BBDebugScope * bbObjectEnumInfo( char * name ) {
	// create something to look up
	struct enum_node node;
	BBDebugScope scope;
	scope.name = name;
	node.scope = &scope;
	
	struct enum_node * found = (struct enum_node *)tree_search((struct tree_root_np *)&node, enum_node_compare, (struct tree_root_np *)enum_root);

	if (found) {
		return found->scope;
	}
	
	return 0;
}

#if defined (__STDC_VERSION__) && __STDC_VERSION__ >= 199901L
extern void * bbObjectToFieldOffset(BBOBJECT o);
#else
void * bbObjectToFieldOffset(BBOBJECT o) {
	if ( !o->clas ) {
		return &bbNullObject;
	}
	return (void*)(((unsigned char*)o) + o->clas->fields_offset);
}
#endif
