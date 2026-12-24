// SPDX-License-Identifier: GPL-2.0-or-later
#include "dpi_rate_lab.h"
#include <assert.h>
#include <errno.h>
#include <pthread.h>
#include <stdio.h>
#include <string.h>

#define CHECK(x) do { ++tests; assert(x); } while (0)
static unsigned tests;
static void *worker(void *arg)
{
	unsigned *accepted = arg;
	for (unsigned i=0;i<1000;i++)
		if (dpi_rate_check("shared",DPI_RATE_UP,1,0)==DPI_RATE_ALLOW)
			++*accepted;
	return NULL;
}
int main(void)
{
	struct dpi_rate_bucket b;
	u64 bytes;
	char id[32];
	CHECK(dpi_rate_check("none",DPI_RATE_UP,10,0)==DPI_RATE_UNCONFIGURED);
	CHECK(dpi_rate_check("",DPI_RATE_UP,10,0)==DPI_RATE_INVALID);
	CHECK(dpi_rate_check("none",(enum dpi_rate_dir)-1,10,0)==DPI_RATE_INVALID);
	CHECK(dpi_rate_check("none",DPI_RATE_UP,0,0)==DPI_RATE_INVALID);
	CHECK(dpi_rate_configure("x",DPI_RATE_UP,0,1,0)==-EINVAL);
	CHECK(dpi_rate_configure("x",DPI_RATE_UP,DPI_RATE_MAX_BPS+1,1,0)==-EINVAL);
	CHECK(dpi_rate_configure("x",DPI_RATE_UP,1,DPI_RATE_MAX_BURST+1,0)==-EINVAL);
	CHECK(dpi_rate_configure("abcdefghijklmnopqrstuvwxyz123456",DPI_RATE_UP,1,1,0)==-EINVAL);
	CHECK(!dpi_rate_configure("x",DPI_RATE_UP,1,2,0));
	CHECK(!dpi_rate_configure("x",DPI_RATE_DOWN,2,3,0));
	CHECK(dpi_rate_check("x",DPI_RATE_UP,2,0)==DPI_RATE_ALLOW);
	CHECK(dpi_rate_check("x",DPI_RATE_DOWN,3,0)==DPI_RATE_ALLOW);
	CHECK(dpi_rate_check("x",DPI_RATE_UP,1,500000000)==DPI_RATE_DROP);
	CHECK(dpi_rate_check("x",DPI_RATE_UP,1,999999999)==DPI_RATE_DROP);
	CHECK(dpi_rate_check("x",DPI_RATE_UP,1,1000000000)==DPI_RATE_ALLOW);
	CHECK(dpi_rate_check("x",DPI_RATE_DOWN,1,500000000)==DPI_RATE_ALLOW);
	CHECK(dpi_rate_check("x",DPI_RATE_UP,1,500000000)==DPI_RATE_DROP);
	CHECK(!dpi_rate_configure("x",DPI_RATE_UP,1,2,1000000000)); /* no reset */
	CHECK(dpi_rate_check("x",DPI_RATE_UP,1,1000000000)==DPI_RATE_DROP);
	CHECK(!dpi_rate_snapshot("x",DPI_RATE_UP,&b)&&b.last_ns==1000000000);
	CHECK(b.passed_bytes==3&&b.dropped_bytes==4);
	CHECK(dpi_rate_check("x",DPI_RATE_UP,2,UINT64_MAX)==DPI_RATE_ALLOW);
	CHECK(dpi_rate_check("x",DPI_RATE_UP,UINT64_MAX,UINT64_MAX)==DPI_RATE_DROP);
	CHECK(!dpi_rate_snapshot("x",DPI_RATE_UP,&b)&&b.dropped_bytes==UINT64_MAX);
	CHECK(!dpi_rate_configure("x",DPI_RATE_UP,0,0,0));
	CHECK(dpi_rate_check("x",DPI_RATE_UP,2,0)==DPI_RATE_UNCONFIGURED);
	CHECK(!dpi_rate_snapshot("x",DPI_RATE_DOWN,&b));
	CHECK(!dpi_rate_configure("x",DPI_RATE_DOWN,0,0,0));
	CHECK(!dpi_rate_configure("y",DPI_RATE_UP,1000000000,16000000,0));
	CHECK(dpi_rate_check("y",DPI_RATE_UP,16000000,0)==DPI_RATE_ALLOW);
	CHECK(dpi_rate_check("y",DPI_RATE_UP,1000000,1000000)==DPI_RATE_ALLOW);
	CHECK(dpi_rate_check("y",DPI_RATE_UP,1,1000000)==DPI_RATE_DROP);
	CHECK(dpi_rate_check("y",DPI_RATE_UP,16000000,UINT64_MAX)==DPI_RATE_ALLOW);
	CHECK(!dpi_rate_configure("y",DPI_RATE_UP,0,0,0));
	CHECK(!dpi_rate_configure("shared",DPI_RATE_UP,1,1000,0));
	pthread_t threads[8];
	unsigned n[8]={0}, total=0;
	for (int i=0;i<8;i++) CHECK(!pthread_create(&threads[i],NULL,worker,&n[i]));
	for (int i=0;i<8;i++) {CHECK(!pthread_join(threads[i],NULL));total+=n[i];}
	CHECK(total==1000);
	CHECK(!dpi_rate_snapshot("shared",DPI_RATE_UP,&b)&&b.passed_pkts==1000&&b.dropped_pkts==7000);
	CHECK(!dpi_rate_configure("shared",DPI_RATE_UP,0,0,0));
	for (unsigned i=0;i<DPI_RATE_RULE_CAP;i++) {
		snprintf(id,sizeof(id),"id%u",i);
		CHECK(!dpi_rate_configure(id,DPI_RATE_UP,100,100,0));
	}
	CHECK(dpi_rate_configure("overflow",DPI_RATE_UP,100,100,0)==-ENOSPC);
	CHECK(dpi_rate_check("id11",DPI_RATE_UP,100,0)==DPI_RATE_ALLOW);
	CHECK(dpi_rate_check("id1",DPI_RATE_UP,100,0)==DPI_RATE_ALLOW);
	CHECK(dpi_rate_check("id11",DPI_RATE_UP,1,0)==DPI_RATE_DROP);
	CHECK(!dpi_rate_configure("id11",DPI_RATE_UP,0,0,0));
	CHECK(!dpi_rate_configure("overflow",DPI_RATE_DOWN,50,50,0));
	CHECK(!dpi_rate_charge_metadata(1500,0,0,0,false,&bytes)&&bytes==1500);
	CHECK(!dpi_rate_charge_metadata(6040,40,1500,4,false,&bytes)&&bytes==6160);
	CHECK(!dpi_rate_charge_metadata(6041,40,1500,5,false,&bytes)&&bytes==6201);
	CHECK(dpi_rate_charge_metadata(6041,40,1500,4,false,&bytes)==-EINVAL);
	CHECK(!dpi_rate_charge_metadata(6041,40,1500,4,true,&bytes)&&bytes==6201);
	CHECK(dpi_rate_charge_metadata(40,40,1500,1,false,&bytes)==-EINVAL);
	CHECK(dpi_rate_charge_metadata(100,0,100,1,false,&bytes)==-EINVAL);
	CHECK(dpi_rate_charge_metadata(100,20,0,1,false,&bytes)==-EINVAL);
	CHECK(dpi_rate_charge_metadata(100000,1,1,0,true,&bytes)==-EINVAL);
	CHECK(dpi_rate_charge_metadata(100,0,0,0,false,NULL)==-EINVAL);
	printf("%u checks PASS; 8 concurrent workers, exact 1000 shared tokens\n",tests);
	return 0;
}
